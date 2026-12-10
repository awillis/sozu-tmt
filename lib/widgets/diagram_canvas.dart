import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/widgets/policy_overlay.dart';
import 'package:sozu_tmt/widgets/interaction_handler.dart';
import 'package:sozu_tmt/widgets/canvas_renderer.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/lock_manager.dart';

/// A widget that renders a Sozu Diagram on a 40-pixel snapped grid.
/// Uses a Stack layout to layer:
///   1. Grid background
///   2. Boundary / container / node / flow renderables
///   3. Policy overlay
///   4. Mentor feedback overlay
class DiagramCanvas extends StatefulWidget {
  final Diagram diagram;
  final Function(FlowStencil) onFlowCreated;

  const DiagramCanvas({
    super.key,
    required this.diagram,
    required this.onFlowCreated,
  });

  @override
  State<DiagramCanvas> createState() => _DiagramCanvasState();
}

class _DiagramCanvasState extends State<DiagramCanvas> {
  late InteractionHandler _interactionHandler;
  late CanvasRenderer _renderer;
  final ValidationDispatcher _dispatcher = ValidationDispatcher();
  late FeedbackManager _feedbackManager;
  late LockManager _lockManager;

  List<String> _validationErrors = [];
  List<MentorMessage> _mentorMessages = [];

  @override
  void initState() {
    super.initState();
    _lockManager = LockManager();
    _interactionHandler = InteractionHandler(
      diagram: widget.diagram,
      onFlowCreated: widget.onFlowCreated,
      lockManager: _lockManager,
      validationDispatcher: _dispatcher,
    );
    _renderer = CanvasRenderer(
      diagram: widget.diagram,
      interactionHandler: _interactionHandler,
    );
    _feedbackManager = FeedbackManager();
  }

  @override
  void didUpdateWidget(DiagramCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _renderer = CanvasRenderer(
      diagram: widget.diagram,
      interactionHandler: _interactionHandler,
    );
  }

  @override
  void dispose() {
    _dispatcher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 1. Grid background
        _buildGrid(),

        // 2. Renderables (boundaries, containers, flows, nodes, preview flow)
        ..._renderer.buildRenderables(),

        // 3. Policy overlay
        PolicyOverlay(errors: _validationErrors),

        // 4. Mentor feedback overlay
        if (_mentorMessages.isNotEmpty)
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.all(8),
              color: Colors.blue.withOpacity(0.9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var msg in _mentorMessages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Icon(_mentorIcon(msg), size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              msg.text,
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGrid() {
    return CustomPaint(
      size: Size.infinite,
      painter: _GridPainter(),
    );
  }

  /// Custom painter that draws a 40-pixel grid.
  class _GridPainter extends CustomPainter {
    @override
    void paint(Canvas canvas, Size size) {
      final paint = Paint()
        ..color = Colors.grey.withOpacity(0.1)
        ..strokeWidth = 0.5;

      // Vertical lines
      for (double x = 0; x <= size.width; x += GeometryEngine.gridSpacing) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      // Horizontal lines
      for (double y = 0; y <= size.height; y += GeometryEngine.gridSpacing) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    }

    @override
    bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
  }
}

/// Represents a mentor-style feedback message.
class MentorMessage {
  final String text;
  final String id;
  final int priority;

  const MentorMessage({
    required this.text,
    this.id = 'mentor-${DateTime.now().millisecondsSinceEpoch}',
    this.priority = 0,
  });

  static const List<MentorMessage> empty = [];

  static List<MentorMessage> fromErrors(List<String> errors) {
    if (errors.isEmpty) return empty;

    final messages = <MentorMessage>[];
    for (var i = 0; i < errors.length && i < 5; i++) {
      messages.add(
        MentorMessage(
          text: '⚠️  ${errors[i]}',
          priority: 1,
        ),
      );
    }
    return messages;
  }
}

IconData _nodeIcon(StencilType type) {
  switch (type) {
    case StencilType.server:
      return Icons.cloud;
    case StencilType.client:
      return Icons.laptop;
    case StencilType.database:
      return Icons.storage;
    case StencilType.application:
      return Icons.code;
    case StencilType.service:
      return Icons.settings;
    case StencilType.firewall:
      return Icons.security;
    case StencilType.boundary:
      return Icons.border_all;
    case StencilType.dataFlow:
      return Icons.send;
    case StencilType.controlFlow:
      return Icons.arrow_forward;
    case StencilType.perimeter:
      return Icons.shield;
    case StencilType.crossBoundary:
      return Icons.arrow_upward;
    case StencilType.external:
      return Icons.external_link;
    case StencilType.external_service:
      return Icons.cloud_off;
    default:
      return Icons.circle;
  }
}

IconData _mentorIcon(MentorMessage msg) {
  if (msg.priority >= 2) return Icons.error;
  if (msg.priority >= 1) return Icons.warning;
  return Icons.info;
}
