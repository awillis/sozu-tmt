import 'package:sozu_tmt/models/sozu_model.dart';

/// Represents a human-friendly, "mentor-style" feedback message.
class MentorMessage {
  final String title;
  final String description;
  final String recommendedAction;
  final String? policyId;

  const MentorMessage({
    required this.title,
    required this.description,
    required this.recommendedAction,
    this.policyId,
  });
}

/// Coordinates the translation of raw Rego policy errors into mentored feedback.
class FeedbackManager {
  /// Returns a list of mentored feedback messages based on raw error messages.
  /// This allows the UI to show helpful guidance rather than just raw error strings.
  List<MentorMessage> getMentorMessages(List<String> rawErrors) {
    final mentorMessages = <MentorMessage>[];

    for (final error in rawErrors) {
      final message = _matchErrorToMentorMessage(error);
      if (message != null) {
        mentorMessages.add(message);
      } else {
        // Fallback for unhandled errors
        mentorMessages.add(MentorMessage(
          title: "Policy Violation",
          description: error,
          recommendedAction: "Please review your architecture to ensure it aligns with security best practices.",
        ));
      }
    }

    return mentorMessages;
  }

  /// Internal mapping of error patterns to mentor messages.
  MentorMessage? _matchErrorToMentorMessage(String error) {
    if (error.contains('missing a source node')) {
      return const MentorMessage(
        title: "Missing Source Node",
        description: "A flow requires a starting point (source node) to define its origin in the network.",
        recommendedAction: "Identify the originating component (e.g., a Server or Gateway) and link it as the source of the flow.",
        policyId: "connection_integrity.rego",
      );
    }

    if (error.contains('missing a target node')) {
      return const MentorMessage(
        title: "Missing Target Node",
        description: "A flow requires a destination (target node) to define its endpoint.",
        recommendedAction: "Identify the receiving component (e.g., a Database or Storage Bucket) and link it as the target of the flow.",
        policyId: "connection_integrity.rego",
      );
    }

    if (error.contains('missing a flow type')) {
      return const MentorMessage(
        title: "Missing Flow Type",
        description: "Every connection must have a defined type (e.g., HTTPS, SSH, TCP) to describe the communication protocol.",
        recommendedAction: "Assign a relevant protocol type to the connection.",
        policyId: "connection_integrity.rego",
      );
    }

    if (error.contains('must have at least one subnet')) {
      return const MentorMessage(
        title: "Empty VPC",
        description: "A VPC is a network boundary that must contain at least one subnet to host resources.",
        recommendedAction: "Add a subnet to your VPC to provide a logical segment for your infrastructure.",
        policyId: "vpc_integrity.rego",
      );
    }

    return null;
  }
}