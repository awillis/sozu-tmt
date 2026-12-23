import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';
import 'package:sozu_tmt/services/validation_engine.dart';
import 'package:web/web.dart' as web;

class _WorkerValidationResult {
  final List<String> errors;
  final List<PolicyViolation> violations;

  const _WorkerValidationResult({
    this.errors = const [],
    this.violations = const [],
  });
}

/// Web implementation of [ValidationEngine] backed by `web/workers/validation_worker.js`
/// (`sozu-wasm` off the main thread), with a main-thread fallback via [SozuCoreBridge].
class WebValidationEngine implements ValidationEngine {
  static const _workerScriptPath = 'workers/validation_worker.js';
  static const _requestTimeout = Duration(seconds: 30);

  final RegoEvaluator _evaluator;
  web.Worker? _worker;
  bool _workerUnavailable = false;
  bool _disposed = false;
  int _nextRequestId = 0;
  final Map<int, Completer<_WorkerValidationResult>> _pending = {};

  WebValidationEngine({RegoEvaluator? evaluator})
      : _evaluator = evaluator ?? RegoEvaluator();

  web.Worker? _ensureWorker() {
    if (_disposed || _workerUnavailable) return null;
    if (_worker != null) return _worker;

    try {
      final worker = web.Worker(
        _workerScriptPath.toJS,
        web.WorkerOptions(type: 'module'),
      );
      worker.onmessage = ((web.MessageEvent event) {
        _handleMessage(event.data.dartify());
      }).toJS;
      worker.onerror = ((web.Event event) {
        debugPrint('Validation worker error; falling back to main thread.');
        _failAllPending(StateError('Validation worker error'));
        _worker?.terminate();
        _worker = null;
        _workerUnavailable = true;
      }).toJS;
      _worker = worker;
      return worker;
    } catch (e) {
      debugPrint('Failed to spawn validation worker: $e');
      _workerUnavailable = true;
      return null;
    }
  }

  void _handleMessage(Object? raw) {
    if (raw is! Map) return;
    final id = raw['originalId'];
    if (id is! int) return;

    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return;

    final rawErrors = raw['errors'];
    final errors = rawErrors is List
        ? rawErrors.map((e) => e.toString()).toList()
        : const <String>[];

    final rawViolations = raw['violations'];
    final violations = rawViolations is List
        ? rawViolations
            .whereType<Map>()
            .map((e) => PolicyViolation.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <PolicyViolation>[];

    completer.complete(
      _WorkerValidationResult(errors: errors, violations: violations),
    );
  }

  void _failAllPending(Object error) {
    final pending = _pending.values.toList();
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
    }
  }

  Future<_WorkerValidationResult?> _runInWorker(Diagram diagram) async {
    final worker = _ensureWorker();
    if (worker == null) return null;

    final id = _nextRequestId++;
    final completer = Completer<_WorkerValidationResult>();
    _pending[id] = completer;

    final extraPolicies = await _evaluator.loadPolicies(diagram);
    final payload = <String, Object?>{
      'type': 'validate',
      'id': id,
      'diagramJson': jsonEncode(diagram.toCoreJson()),
      'includeBuiltins': true,
      'extraPoliciesJson':
          extraPolicies.isEmpty ? null : jsonEncode(extraPolicies),
    };

    try {
      worker.postMessage(payload.jsify());
      return await completer.future.timeout(_requestTimeout);
    } catch (e) {
      _pending.remove(id);
      debugPrint('Worker validation failed, using fallback: $e');
      return null;
    }
  }

  @override
  Future<List<String>> validate(Diagram diagram) async {
    if (_disposed) return const [];

    final workerResult = await _runInWorker(diagram);
    if (workerResult != null) {
      return workerResult.errors;
    }

    // Main-thread fallback via globalThis.sozuWasm / Dart structural checks.
    await Future<void>.delayed(Duration.zero);
    final regoErrors = await _evaluator.evaluate(diagram);
    final structuralErrors = PolicyValidator.validate(diagram);
    return {...regoErrors, ...structuralErrors}.toList();
  }

  @override
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram) async {
    if (_disposed) return const [];

    final workerResult = await _runInWorker(diagram);
    if (workerResult != null) {
      if (workerResult.violations.isNotEmpty) {
        return FeedbackManager()
            .getMentorMessagesFromViolations(workerResult.violations);
      }
      return FeedbackManager().getMentorMessages(workerResult.errors);
    }

    final violations = await _evaluator.evaluateStructured(diagram);
    if (violations.isNotEmpty) {
      return FeedbackManager().getMentorMessagesFromViolations(violations);
    }
    final rawErrors = await validate(diagram);
    return FeedbackManager().getMentorMessages(rawErrors);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _worker?.terminate();
    _worker = null;
    final pending = _pending.values.toList();
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.complete(const _WorkerValidationResult());
      }
    }
  }
}
