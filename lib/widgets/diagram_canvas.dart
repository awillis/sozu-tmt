import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/widgets/policy_overlay.dart';
import 'package:sozu_tmt/widgets/interaction_handler.dart';
import 'package:sozu_tmt/widgets/canvas_renderer.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';

/// A widget that renders a Sozu Diagram on a 40-pixel snapped grid.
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
  final GeometryEngine _geometry = GeometryEngine();
  late InteractionHandler _interactionHandler;
  late CanvasRenderer _renderer;

  List<String> _validationErrors = [];

  final ValidationDispatcher _dispatcher = ValidationDispatcher();

  @override
  void initState() {
    super.initState();
    _interactionHandler = InteractionHandler(
      diagram: widget.diagram,
      onFlowCreated: widget.onFlowCreated,
      geometry: _geometry,
      lockManager: LockManager(),
      validationDispatcher: _dispatcher,
    );
    _renderer = CanvasRenderer(
      diagram: widget.diagram,
      interactionHandler: _interactionHandler,
      geometry: _geometry,
    );

    // Subscribe to validation results
    _dispatcher.results.listen((errors) {
      if (mounted) {
        setState(() {
          _validationErrors = errors;
        });
      }
    });

    _dispatcher.dispatch(
      ModelChangeEvent(type: ChangeType.stencilAdded, id: widget.diagram.id),
      widget.diagram,
    );
  }

  @override
  void dispose() {
    _dispatcher.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Stack(
        children: [
          // Validation Overlay
          PolicyOverlay(errors: _validationErrors),

          // Render Diagram components
          ..._renderer.buildRenderables(),
        ],
      ),
    );
  }
}