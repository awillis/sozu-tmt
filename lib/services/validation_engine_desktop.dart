import 'dart:async';
import 'dart:isolate';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/validation_engine.dart';

/// Desktop implementation of [ValidationEngine] using Dart Isolates backed by `sozu-ffi`.
class DesktopValidationEngine implements ValidationEngine {
  final RegoEvaluator _evaluator;
  bool _disposed = false;

  DesktopValidationEngine({RegoEvaluator? evaluator})
      : _evaluator = evaluator ?? RegoEvaluator();

  @override
  Future<List<String>> validate(Diagram diagram) async {
    if (_disposed) return const [];

    final diagramJson = diagram.toJson();
    final policies = await _evaluator.loadPolicies(diagram);

    try {
      return await Isolate.run(() {
        final isolatedDiagram = Diagram.fromJson(diagramJson);
        final regoErrors = RegoEvaluator.evaluateSync(isolatedDiagram, policies);
        final structuralErrors = PolicyValidator.validate(isolatedDiagram);
        return {...regoErrors, ...structuralErrors}.toList();
      }).timeout(
        const Duration(seconds: 30),
        onTimeout: () => _runFallback(diagram, policies),
      );
    } catch (_) {
      return _runFallback(diagram, policies);
    }
  }

  List<String> _runFallback(Diagram diagram, Map<String, String> policies) {
    final regoErrors = RegoEvaluator.evaluateSync(diagram, policies);
    final structuralErrors = PolicyValidator.validate(diagram);
    return {...regoErrors, ...structuralErrors}.toList();
  }

  @override
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram) async {
    final violations = await _evaluator.evaluateStructured(diagram);
    if (violations.isNotEmpty) {
      return FeedbackManager().getMentorMessagesFromViolations(violations);
    }
    final rawErrors = await validate(diagram);
    return FeedbackManager().getMentorMessages(rawErrors);
  }

  @override
  void dispose() {
    _disposed = true;
  }
}
