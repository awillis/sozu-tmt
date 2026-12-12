import 'package:sozu_tmt/services/sozu_core_bridge.dart';

/// Represents a human-friendly, "mentor-style" feedback message.
class MentorMessage {
  final String title;
  final String description;
  final String recommendedAction;
  final String? policyId;
  final String? ruleId;
  final String? entityId;
  final String severity;

  const MentorMessage({
    required this.title,
    required this.description,
    required this.recommendedAction,
    this.policyId,
    this.ruleId,
    this.entityId,
    this.severity = 'error',
  });
}

/// Coordinates translation of structured `sozu-core` [PolicyViolation]s (or raw
/// error strings) into mentored feedback for the UI.
class FeedbackManager {
  /// Translates structured `sozu-core` policy violations keyed by canonical `rule_id`.
  List<MentorMessage> getMentorMessagesFromViolations(
    List<PolicyViolation> violations,
  ) {
    return violations.map(_mapViolation).toList();
  }

  /// Backwards-compatible translation from raw error strings.
  List<MentorMessage> getMentorMessages(List<String> rawErrors) {
    final mentorMessages = <MentorMessage>[];
    for (final error in rawErrors) {
      final message = _matchErrorToMentorMessage(error);
      mentorMessages.add(
        message ??
            MentorMessage(
              title: 'Policy Violation',
              description: error,
              recommendedAction:
                  'Review your architecture to ensure it aligns with security best practices.',
            ),
      );
    }
    return mentorMessages;
  }

  MentorMessage _mapViolation(PolicyViolation violation) {
    switch (violation.ruleId) {
      case 'connection_integrity.missing_source':
        return MentorMessage(
          title: 'Missing Source Node',
          description: violation.message,
          recommendedAction:
              'Link an originating component (e.g., Server or Client) as the source of this flow.',
          policyId: 'connection_integrity.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'connection_integrity.missing_target':
        return MentorMessage(
          title: 'Missing Target Node',
          description: violation.message,
          recommendedAction:
              'Link a receiving component (e.g., Database or Service) as the target of this flow.',
          policyId: 'connection_integrity.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'connection_integrity.dangling_source':
      case 'connection_integrity.dangling_target':
        return MentorMessage(
          title: 'Dangling Connection',
          description: violation.message,
          recommendedAction:
              'Reconnect or remove the dangling flow so all paths resolve to valid diagram nodes.',
          policyId: 'connection_integrity.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'classification_security.unauthenticated_sensitive_flow':
        return MentorMessage(
          title: 'Unauthenticated Sensitive Data Flow',
          description: violation.message,
          recommendedAction:
              'Enable authentication (`auth_required`) on flows carrying Confidential or higher data.',
          policyId: 'classification_security.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'classification_security.unauthenticated_regulated_caveat':
        return MentorMessage(
          title: 'Unauthenticated Regulated Data Flow',
          description: violation.message,
          recommendedAction:
              'Require strong authentication and review access controls for PII/PHI/PCI/AuthSecret flows.',
          policyId: 'classification_security.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'boundary_integrity.empty_perimeter':
        return MentorMessage(
          title: 'Empty Perimeter Boundary',
          description: violation.message,
          recommendedAction:
              'Place at least one workload node inside the perimeter boundary or remove unused boundaries.',
          policyId: 'boundary_integrity.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      case 'boundary_integrity.unauthenticated_external_flow':
        return MentorMessage(
          title: 'Unauthenticated External Boundary Crossing',
          description: violation.message,
          recommendedAction:
              'Require authentication whenever non-public data crosses an external client or service boundary.',
          policyId: 'boundary_integrity.rego',
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
      default:
        return MentorMessage(
          title: 'Policy Violation',
          description: violation.message,
          recommendedAction:
              'Review the flagged entity against your active Rego security policies.',
          policyId: violation.packageName,
          ruleId: violation.ruleId,
          entityId: violation.entityId,
          severity: violation.severity,
        );
    }
  }

  MentorMessage? _matchErrorToMentorMessage(String error) {
    if (error.contains('missing a source node')) {
      return const MentorMessage(
        title: 'Missing Source Node',
        description:
            'A flow requires a starting point (source node) to define its origin in the network.',
        recommendedAction:
            'Identify the originating component (e.g., a Server or Gateway) and link it as the source of the flow.',
        policyId: 'connection_integrity.rego',
      );
    }

    if (error.contains('missing a target node')) {
      return const MentorMessage(
        title: 'Missing Target Node',
        description:
            'A flow requires a destination (target node) to define its endpoint.',
        recommendedAction:
            'Identify the receiving component (e.g., a Database or Storage Bucket) and link it as the target of the flow.',
        policyId: 'connection_integrity.rego',
      );
    }

    if (error.contains('without authentication')) {
      return MentorMessage(
        title: 'Authentication Required',
        description: error,
        recommendedAction:
            'Enable authentication on this flow to protect sensitive or boundary-crossing traffic.',
        policyId: 'classification_security.rego',
      );
    }

    if (error.contains('no workload nodes') ||
        error.contains('must have at least one subnet')) {
      return const MentorMessage(
        title: 'Empty Perimeter Boundary',
        description:
            'A perimeter boundary should contain at least one workload node.',
        recommendedAction:
            'Add a workload node inside your boundary to segment your infrastructure.',
        policyId: 'boundary_integrity.rego',
      );
    }

    if (error.contains('references unknown')) {
      return const MentorMessage(
        title: 'Dangling Connection',
        description:
            'A flow points to a node ID that no longer exists in this diagram.',
        recommendedAction:
            'Reconnect or remove the dangling flow so all data paths resolve to valid components.',
        policyId: 'connection_integrity.rego',
      );
    }

    return null;
  }
}
