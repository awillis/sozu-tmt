import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

/// Service for validating the structural integrity of Sozu diagrams.
/// Delegates to `sozu-core` (`validate_diagram_json`) when the native/WASM bridge
/// is loaded, with a pure-Dart fallback for headless test environments.
class PolicyValidator {
  /// Validates a diagram and returns human-readable error messages.
  static List<String> validate(Diagram diagram) {
    final bridge = SozuCoreBridge.instance;
    if (bridge.isAvailable) {
      return bridge.validateDiagram(diagram).map((i) => i.message).toList();
    }
    return validateConnections(diagram);
  }

  /// Local structural fallback validating connection endpoints and dangling references.
  static List<String> validateConnections(Diagram diagram) {
    final errors = <String>[];
    final nodeIds = diagram.nodes.map((n) => n.id).toSet();

    for (final flow in diagram.flows) {
      final src = flow.sourceNodeId?.trim() ?? '';
      final dst = flow.targetNodeId?.trim() ?? '';

      if (src.isEmpty) {
        errors.add("Flow '${flow.id}' is missing a source node.");
      } else if (!nodeIds.contains(src)) {
        errors.add("Flow '${flow.id}' references unknown source node '$src'.");
      }

      if (dst.isEmpty) {
        errors.add("Flow '${flow.id}' is missing a target node.");
      } else if (!nodeIds.contains(dst)) {
        errors.add("Flow '${flow.id}' references unknown target node '$dst'.");
      }

      if (src.isNotEmpty && src == dst) {
        errors.add("Flow '${flow.id}' cannot connect node '$src' to itself.");
      }
    }

    return errors;
  }
}
