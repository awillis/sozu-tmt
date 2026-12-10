import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/policy_validator.dart';

/// Abstract base class for the validation engine.
/// This allows for different implementations for different platforms
/// (e.g., Isolates for Desktop, Web Workers for Web).
abstract class ValidationEngine {
  /// Validates the given diagram and returns a list of error messages.
  Future<List<String>> validate(Diagram diagram);

  /// Validates the given diagram and returns a list of mentored feedback messages.
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram);

  /// Disposes of any resources held by the engine.
  void dispose();
}

/// A synchronous implementation of the validation engine.
/// Used for initial development and as a fallback.
class SynchronousValidationEngine implements ValidationEngine {
  @override
  Future<List<String>> validate(Diagram diagram) async {
    return PolicyValidator.validate(diagram);
  }

  @override
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram) async {
    final rawErrors = await validate(diagram);
    final feedbackManager = FeedbackManager();
    return feedbackManager.getMentorMessages(rawErrors);
  }

  @override
  void dispose() {}
}