import 'dart:async';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/validation_engine.dart';

/// Web implementation of [ValidationEngine] backed by `sozu-wasm` via [SozuCoreBridge].
class WebValidationEngine implements ValidationEngine {
  final RegoEvaluator _evaluator;
  bool _disposed = false;

  WebValidationEngine({RegoEvaluator? evaluator})
      : _evaluator = evaluator ?? RegoEvaluator();

  @override
  Future<List<String>> validate(Diagram diagram) async {
    if (_disposed) return const [];

    // Yield to the browser event loop so frame rendering stays responsive.
    await Future<void>.delayed(Duration.zero);

    final regoErrors = await _evaluator.evaluate(diagram);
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
