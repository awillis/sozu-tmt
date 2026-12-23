import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';
import 'package:sozu_tmt/services/lock_manager.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';
import 'package:sozu_tmt/widgets/canvas_renderer.dart';
import 'package:sozu_tmt/widgets/interaction_handler.dart';
import 'package:sozu_tmt/widgets/policy_overlay.dart';

/// A widget that renders a Sozu Diagram on a 40-pixel snapped grid.
/// Uses a Stack layout to layer:
///   1. Interactive pan/zoom canvas (grid + boundaries/containers/flows/nodes)
///   2. Policy violation overlay
///   3. Mentor feedback overlay
class DiagramCanvas extends StatefulWidget {
  final Diagram diagram;
  final ValueChanged<FlowStencil> onFlowCreated;

  const DiagramCanvas({
    super.key,
    required this.diagram,
    required this.onFlowCreated,
  });

  @override
  State<DiagramCanvas> createState() => _DiagramCanvasState();
}

class _DiagramCanvasState extends State<DiagramCanvas> {
  final GeometryEngine _geometry = GeometryEngine();
  final ValidationDispatcher _dispatcher = ValidationDispatcher();
  late final LockManager _lockManager;
  late final InteractionHandler _interactionHandler;

  StreamSubscription<List<String>>? _resultsSub;
  StreamSubscription<List<MentorMessage>>? _mentorSub;

  List<String> _validationErrors = const [];
  List<MentorMessage> _mentorMessages = const [];

  @override
  void initState() {
    super.initState();
    _lockManager = LockManager();
    _interactionHandler = InteractionHandler(
      diagram: widget.diagram,
      onFlowCreated: widget.onFlowCreated,
      geometry: _geometry,
      lockManager: _lockManager,
      validationDispatcher: _dispatcher,
    )..addListener(_onInteractionChanged);

    _resultsSub = _dispatcher.results.listen((errors) {
      if (!mounted) return;
      setState(() => _validationErrors = errors);
    });

    _mentorSub = _dispatcher.mentorResults.listen((messages) {
      if (!mounted) return;
      setState(() => _mentorMessages = messages);
    });

    _triggerInitialValidation();
  }

  void _onInteractionChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _triggerInitialValidation() {
    _dispatcher.dispatch(
      ModelChangeEvent(type: ChangeType.stencilUpdated, id: widget.diagram.id),
      widget.diagram,
    );
  }

  @override
  void didUpdateWidget(DiagramCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diagram.id != widget.diagram.id ||
        !identical(oldWidget.diagram, widget.diagram)) {
      _interactionHandler.updateDiagram(widget.diagram);
      _triggerInitialValidation();
    }
  }

  @override
  void dispose() {
    _interactionHandler.removeListener(_onInteractionChanged);
    _interactionHandler.dispose();
    _resultsSub?.cancel();
    _mentorSub?.cancel();
    _dispatcher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final renderer = CanvasRenderer(
      diagram: widget.diagram,
      interactionHandler: _interactionHandler,
      geometry: _geometry,
    );

    return Stack(
      children: [
        // 1. Pan/zoom interactive surface with grid & renderables
        Positioned.fill(
          child: InteractiveViewer(
            constrained: false,
            boundaryMargin: const EdgeInsets.all(200),
            minScale: 0.5,
            maxScale: 2.5,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _interactionHandler.clearSelection,
              child: SizedBox(
                width: 2400,
                height: 1600,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _GridPainter()),
                    ),
                    ...renderer.buildRenderables(),
                  ],
                ),
              ),
            ),
          ),
        ),

        // 2. Policy overlay
        PolicyOverlay(errors: _validationErrors),

        // 3. Mentor feedback overlay
        if (_mentorMessages.isNotEmpty)
          Positioned(
            top: 10,
            left: 10,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                color: Colors.blue.shade800.withValues(alpha: 0.94),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.lightbulb_outline,
                              size: 16, color: Colors.amberAccent),
                          SizedBox(width: 6),
                          Text(
                            'Mentor Guidance',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (final msg in _mentorMessages.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                msg.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                msg.recommendedAction,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Custom painter that draws a 40-pixel snapped grid.
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.18)
      ..strokeWidth = 0.5;

    for (double x = 0; x <= size.width; x += GeometryEngine.gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += GeometryEngine.gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
