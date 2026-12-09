import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/widgets/interaction_handler.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';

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
      ...diagram.boundaries.map((boundary) => _drawBoundary(boundary)),
      ...diagram.containerStencils.map((container) => _drawContainer(container)),
      ...diagram.flows.map((flow) => _drawFlow(flow)),
      if (interactionHandler.activeSourceNodeId != null && interactionHandler.connectionStart != null)
        _drawPreviewFlow(),
      ...diagram.nodes.map((node) => _drawNode(node)),
    ];
  }

  Widget _drawNode(NodeStencil node) {
    final (snappedX, snappedY) = geometry.snapToGrid(node.x, node.y);
    
    return Positioned(
      left: snappedX,
      top: snappedY,
      child: GestureDetector(
        onTap: () {
          interactionHandler.handleNodeTap(node);
        },
        onHorizontalDragUpdate: (details) {
          interactionHandler.handleNodeDrag(node, details);
        },
        onVerticalDragUpdate: (details) {
          interactionHandler.handleNodeDrag(node, details);
        },
        onLongPressStart: (details) {
          interactionHandler.handleNodeLongPressStart(node, details);
        },
        onLongPressEnd: (details) {
          interactionHandler.handleNodeLongPressEnd(details);
        },
        child: Container(
          width: 100,
          height: 60,
          decoration: BoxDecoration(
            color: interactionHandler.selectedNode == node ? Colors.indigo.shade100 : Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: interactionHandler.selectedNode == node ? Colors.indigo : Colors.indigo.shade700,
              width: interactionHandler.selectedNode == node ? 3 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: const Offset(2, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_nodeIcon(node.type), size: 24),
              const SizedBox(height: 4),
              Text(
                node.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              if (node.classification != const DataClassification(0))
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    'CLASSIFIED',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawFlow(FlowStencil flow) {
    final source = diagram.nodes.firstWhere((n) => n.id == flow.sourceNodeId);
    final target = diagram.nodes.firstWhere((n) => n.id == flow.targetNodeId);
    
    final (startX, startY) = geometry.getFlowStart(source);
    final (endX, endY) = geometry.getFlowEnd(target);
    
    return Positioned(
      left: startX,
      top: startY,
      child: Container(
        width: (endX - startX).abs(),
        height: 2,
        color: Colors.grey.shade400,
      ),
    );
  }

  Widget _drawPreviewFlow() {
    final source = diagram.nodes.firstWhere((n) => n.id == interactionHandler.activeSourceNodeId);
    final (startX, startY) = geometry.getFlowStart(source);
    
    final double endX = interactionHandler.connectionStart!.dx;
    final double endY = interactionHandler.connectionStart!.dy;
    
    return Positioned(
      left: startX,
      top: startY,
      child: Container(
        width: (endX - startX).abs(),
        height: 2,
        color: Colors.blue.withOpacity(0.5),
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
        height: 2,
        color: Colors.grey.shade400,
      ),
    );
  }

  Widget _drawContainer(ContainerStencil container) {
    final (snappedX, snappedY) = geometry.snapToGrid(container.x, container.y);
    
    return Positioned(
      left: snappedX,
      top: snappedY,
      child: GestureDetector(
        onTap: () {
          interactionHandler.handleContainerTap(container);
        },
        onHorizontalDragUpdate: (details) {
          interactionHandler.handleContainerDrag(container, details);
        },
        onVerticalDragUpdate: (details) {
          interactionHandler.handleContainerDrag(container, details);
        },
        child: Container(
          width: 200,
          height: 150,
          decoration: BoxDecoration(
            border: Border.all(
              color: interactionHandler.selectedContainer == container ? Colors.green : Colors.green,
              width: interactionHandler.selectedContainer == container ? 3 : 2,
            ),
            color: Colors.green.withOpacity(0.05),
          ),
          child: Center(child: Text(container.name)),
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
      default:
        return Icons.circle;
    }
  }
}
