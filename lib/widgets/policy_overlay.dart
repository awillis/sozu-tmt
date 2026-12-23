import 'package:material_ui/material_ui.dart';

/// A widget that renders policy validation errors on the diagram.
class PolicyOverlay extends StatelessWidget {
  final List<String>? errors;

  const PolicyOverlay({super.key, required this.errors});

  @override
  Widget build(BuildContext context) {
    final activeErrors = errors;
    if (activeErrors == null || activeErrors.isEmpty) {
      return const SizedBox.shrink();
    }

    return Positioned(
      top: 10,
      right: 10,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          color: Colors.red.shade700.withValues(alpha: 0.92),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              'Policy Violations: ${activeErrors.join(", ")}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}
