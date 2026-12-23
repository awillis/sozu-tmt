import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';
import 'package:sozu_tmt/widgets/interaction_handler.dart';

/// Handles the visual rendering of a Sozu Diagram.
class CanvasRenderer {
  final Diagram diagram;
  final InteractionHandler interactionHandler;
  final GeometryEngine geometry;

  CanvasRenderer({
    required this.diagram,
    required this.interactionHandler,
    required this.geometry,
  });

  List<Widget> buildRenderables() {
    return [
      ...diagram.boundaries.map(_drawBoundary),
      ...diagram.containerStencils.map(_drawContainer),
      _buildFlowsLayer(),
      ...diagram.nodes.map(_drawNode),
    ];
  }

  Widget _buildFlowsLayer() {
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _FlowLayerPainter(
            diagram: diagram,
            geometry: geometry,
            activeSourceNodeId: interactionHandler.activeSourceNodeId,
            connectionEnd: interactionHandler.connectionEnd,
          ),
        ),
      ),
    );
  }

  Widget _drawNode(NodeStencil node) {
    final isSelected = interactionHandler.selectedNode == node;

    return Positioned(
      left: node.x,
      top: node.y,
      child: GestureDetector(
        onTap: () => interactionHandler.handleNodeTap(node),
        onPanUpdate: (details) =>
            interactionHandler.handleNodeDrag(node, details.delta),
        onPanEnd: (_) => interactionHandler.handleNodeDragEnd(node),
        onLongPressStart: (details) {
          final canvasPos = Offset(
            node.x + details.localPosition.dx,
            node.y + details.localPosition.dy,
          );
          interactionHandler.handleNodeLongPressStart(node, canvasPos);
        },
        onLongPressMoveUpdate: (details) {
          final canvasPos = Offset(
            node.x + details.localPosition.dx,
            node.y + details.localPosition.dy,
          );
          interactionHandler.handleNodeLongPressUpdate(canvasPos);
        },
        onLongPressEnd: (details) {
          final canvasPos = Offset(
            node.x + details.localPosition.dx,
            node.y + details.localPosition.dy,
          );
          interactionHandler.handleNodeLongPressEnd(canvasPos);
        },
        child: Container(
          width: GeometryEngine.nodeWidth,
          height: GeometryEngine.nodeHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: isSelected ? Colors.indigo.shade100 : Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? Colors.indigo : Colors.indigo.shade700,
              width: isSelected ? 3 : 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: Offset(2, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_nodeIcon(node.type), size: 22, color: Colors.indigo.shade800),
              const SizedBox(height: 2),
              Text(
                node.name.isNotEmpty ? node.name : node.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
              if (node.classification != const DataClassification(0))
                const Text(
                  'CLASSIFIED',
                  style: TextStyle(
                    fontSize: 8,
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawBoundary(BoundaryStencil boundary) {
    final (snappedX, snappedY) = geometry.snapToGrid(boundary.x, boundary.y);

    return Positioned(
      left: snappedX,
      top: snappedY,
      child: Container(
        width: 300,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.red.shade400, width: 2),
          ),
        ),
        child: Text(
          boundary.name.isNotEmpty ? boundary.name : 'Trust Boundary',
          style: TextStyle(
            fontSize: 10,
            color: Colors.red.shade700,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _drawContainer(ContainerStencil container) {
    final isSelected = interactionHandler.selectedContainer == container;

    return Positioned(
      left: container.x,
      top: container.y,
      child: GestureDetector(
        onTap: () => interactionHandler.handleContainerTap(container),
        onPanUpdate: (details) =>
            interactionHandler.handleContainerDrag(container, details.delta),
        onPanEnd: (_) => interactionHandler.handleContainerDragEnd(container),
        child: Container(
          width: GeometryEngine.containerWidth,
          height: GeometryEngine.containerHeight,
          decoration: BoxDecoration(
            border: Border.all(
              color: isSelected ? Colors.green.shade800 : Colors.green,
              width: isSelected ? 3 : 2,
            ),
            borderRadius: BorderRadius.circular(8),
            color: Colors.green.withValues(alpha: 0.05),
          ),
          child: Center(
            child: Text(
              container.name.isNotEmpty ? container.name : container.id,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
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
        return Icons.swap_horiz;
      case StencilType.external:
        return Icons.open_in_new;
      case StencilType.external_service:
        return Icons.cloud_off;
    }
  }
}

/// Paints directional flow lines and arrowheads between nodes, plus any active preview flow.
class _FlowLayerPainter extends CustomPainter {
  final Diagram diagram;
  final GeometryEngine geometry;
  final String? activeSourceNodeId;
  final Offset? connectionEnd;

  const _FlowLayerPainter({
    required this.diagram,
    required this.geometry,
    required this.activeSourceNodeId,
    required this.connectionEnd,
  });

  NodeStencil? _findNode(String? id) {
    if (id == null) return null;
    for (final node in diagram.nodes) {
      if (node.id == id) return node;
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dataPaint = Paint()
      ..color = Colors.blueGrey.shade500
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final controlPaint = Paint()
      ..color = Colors.amber.shade700
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (final flow in diagram.flows) {
      final source = _findNode(flow.sourceNodeId);
      final target = _findNode(flow.targetNodeId);
      if (source == null || target == null) continue;

      final (sx, sy) = geometry.getFlowStart(source);
      final (ex, ey) = geometry.getFlowEnd(target);
      final paint =
          flow.type == StencilType.controlFlow ? controlPaint : dataPaint;
      _drawArrow(canvas, Offset(sx, sy), Offset(ex, ey), paint);
    }

    if (activeSourceNodeId != null && connectionEnd != null) {
      final source = _findNode(activeSourceNodeId);
      if (source != null) {
        final (sx, sy) = geometry.getFlowStart(source);
        final previewPaint = Paint()
          ..color = Colors.blue.withValues(alpha: 0.6)
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke;
        _drawArrow(canvas, Offset(sx, sy), connectionEnd!, previewPaint);
      }
    }
  }

  void _drawArrow(Canvas canvas, Offset start, Offset end, Paint paint) {
    canvas.drawLine(start, end, paint);

    final angle = atan2(end.dy - start.dy, end.dx - start.dx);
    const arrowLength = 10.0;
    const arrowAngle = pi / 6;

    final p1 = Offset(
      end.dx - arrowLength * cos(angle - arrowAngle),
      end.dy - arrowLength * sin(angle - arrowAngle),
    );
    final p2 = Offset(
      end.dx - arrowLength * cos(angle + arrowAngle),
      end.dy - arrowLength * sin(angle + arrowAngle),
    );

    canvas.drawLine(end, p1, paint);
    canvas.drawLine(end, p2, paint);
  }

  @override
  bool shouldRepaint(covariant _FlowLayerPainter oldDelegate) => true;
}
