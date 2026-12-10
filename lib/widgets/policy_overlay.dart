import 'package:flutter/material.dart';
import 'package:sozu_tmt/services/policy_validator.dart';

/// A widget that renders policy validation errors on the diagram.
class PolicyOverlay extends StatelessWidget {
  final List<String>? errors;

  const PolicyOverlay({super.key, required this.errors});

  @override
  Widget build(BuildContext context) {
    if (errors == null || errors.isEmpty) return const SizedBox.shrink();

    return Positioned(
      top: 10,
      right: 10,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.red.withOpacity(0.8),
        child: Text(
          'Policy Violations: ${errors.join(", ")}',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }
}
