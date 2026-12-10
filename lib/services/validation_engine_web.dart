import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';

/// A web implementation of the validation engine using Web Workers.
/// Runs validation off the main thread to keep the UI responsive.
class WebValidationEngine implements ValidationEngine {
  final RegoEvaluator _evaluator = RegoEvaluator();

  /// Manages the lifecycle of the Web Worker.
  Worker? _worker;
  Completer<void>? _workerReady;

  /// Creates and starts the Web Worker.
  void _ensureWorker() {
    if (_workerReady != null) return;

    _workerReady = Completer<void>();

    _worker = WorkerScript('./web/workers/validation_worker.js');
    _worker?.onMessage.listen((message) {
      final data = message as Map;
      if (data['type'] == 'result') {
        final originalId = data['originalId'] as int;
        if (originalId == _workerReady?.id) {
          _workerReady?.complete(null);
        }
      }
    });

    // Wait for the worker to signal readiness.
    _workerReady?.future.then((_) {
      _workerReady = null;
    });
  }

  @override
  Future<List<String>> validate(Diagram diagram) async {
    _ensureWorker();

    if (_worker == null || _workerReady != null) {
      // Fallback: run synchronously if worker failed to initialize.
      return await _evaluator.evaluate(diagram);
    }

    // Send validation request to the worker.
    final completer = Completer<List<String>>();

    _worker?.postMessage({
      'type': 'validate',
      'id': completer.id,
      'diagramJson': jsonEncode(diagram.toJson()),
    });

    // Wait up to 30 seconds for the result.
    final future = completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        return _evaluator.evaluate(diagram);
      },
    );

    return future;
  }

  @override
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram) async {
    final rawErrors = await validate(diagram);
    final feedbackManager = FeedbackManager();
    return feedbackManager.getMentorMessages(rawErrors);
  }

  @override
  void dispose() {
    _worker?.terminate();
  }
}
