import 'package:sozu_tmt/models/sozu_model.dart';

/// Service for validating the integrity of Sozu diagrams against Rego-based policies.
/// In a production environment, this would interface with a Rego engine (e.g., OPA).
class PolicyValidator {
  /// Validates a diagram and returns a list of error messages.
  /// Currently simulates Rego validation for the 'vpc_integrity' policy.
  static List<String> validate(Diagram diagram) {
    List<String> errors = [];
    
    // Example: vpc_integrity validation
    // Logic: "Ensure that every VPC has at least one subnet."
    // We can infer subnets from nodes of type 'client' or 'server' in a VPC boundary.
    
    // For now, we'll just provide the structure. 
    // Future work: Integrate actual Rego evaluation here.
    
    errors.addAll(validateConnections(diagram));
    
    return errors;
  }


  /// Specifically validates connection integrity.
  static List<String> validateConnections(Diagram diagram) {
    List<String> errors = [];
    
    for (var flow in diagram.flows) {
      if (flow.sourceNodeId == null || flow.sourceNodeId.isEmpty) {
        errors.add('Flow ${flow.id} is missing a source node.');
      }
      if (flow.targetNodeId == null || flow.targetNodeId.isEmpty) {
        errors.add('Flow ${flow.id} is missing a target node.');
      }
      if (flow.type == null || flow.type.isEmpty) {
        errors.add('Flow ${flow.id} is missing a flow type.');
      }
    }
    
    return errors;
  }
}