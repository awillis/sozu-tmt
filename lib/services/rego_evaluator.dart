import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

/// Evaluates Rego policies against a Sozu [Diagram] using the shared Rust `sozu-core`
/// embedded `regorus` engine via [SozuCoreBridge] (FFI on Desktop/Mobile, WASM on Web).
class RegoEvaluator {
  final SozuCoreBridge _bridge;

  RegoEvaluator({SozuCoreBridge? bridge})
      : _bridge = bridge ?? SozuCoreBridge.instance;

  /// Evaluates built-in and diagram-attached Rego policies, returning structured violations.
  Future<List<PolicyViolation>> evaluateStructured(
    Diagram diagram, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) async {
    return evaluateSyncStructured(
      diagram,
      bridge: _bridge,
      includeBuiltins: includeBuiltins,
      extraPolicies: extraPolicies,
    );
  }

  /// Evaluates all policies in the diagram and returns raw error messages.
  Future<List<String>> evaluate(Diagram diagram) async {
    final violations = await evaluateStructured(diagram);
    return violations.map((v) => v.message).toList();
  }

  /// Evaluates all policies in the diagram and returns mentored feedback messages
  /// keyed by canonical `sozu-core` `rule_id`.
  Future<List<MentorMessage>> evaluateWithFeedback(Diagram diagram) async {
    final violations = await evaluateStructured(diagram);
    final feedbackManager = FeedbackManager();
    return feedbackManager.getMentorMessagesFromViolations(violations);
  }

  /// Collects any diagram-scoped custom Rego policies to pass into Isolate/Worker evaluation.
  Future<Map<String, String>> loadPolicies(Diagram diagram) async {
    return Map<String, String>.from(diagram.policies);
  }

  /// Synchronous evaluation helper safe to invoke inside a Dart Isolate.
  static List<PolicyViolation> evaluateSyncStructured(
    Diagram diagram, {
    SozuCoreBridge? bridge,
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) {
    final activeBridge = bridge ?? SozuCoreBridge.instance;
    if (!activeBridge.isAvailable) {
      return const [];
    }
    return activeBridge.evaluateDiagram(
      diagram,
      includeBuiltins: includeBuiltins,
      extraPolicies: extraPolicies,
    );
  }

  /// Synchronous message-list evaluation helper compatible with Isolate validation.
  static List<String> evaluateSync(
    Diagram diagram, [
    Map<String, String>? extraPolicies,
  ]) {
    return evaluateSyncStructured(diagram, extraPolicies: extraPolicies)
        .map((v) => v.message)
        .toList();
  }
}
