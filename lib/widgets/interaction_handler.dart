import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';
import 'package:sozu_tmt/services/lock_manager.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';

/// Handles all user interactions for the Sozu Diagram, including selection,
/// dragging, and connection creation.
class InteractionHandler {
  final Diagram diagram;
  final Function(FlowStencil) onFlowCreated;
  final GeometryEngine geometry;
  final LockManager lockManager;

  InteractionHandler({
    required this.diagram,
    required this.onFlowCreated,
    required this.geometry,
    this.lockManager = LockManager(),
    this.validationDispatcher = ValidationDispatcher(),
  });

  NodeStencil? selectedNode;
  ContainerStencil? selectedContainer;
  String? activeSourceNodeId;
  Offset? connectionStart;

  void handleNodeTap(NodeStencil node) {
    if (lockManager.getLockState(node.id) == LockState.locked) return;
    
    selectedNode = node;
    selectedContainer = null;
  }

  void handleNodeDrag(NodeStencil node, Offset details) {
    if (selectedNode == node) {
      if (lockManager.getLockState(node.id) == LockState.locked) return;
      
      final (nx, ny) = geometry.snapToGrid(node.x + details.dx, node.y + details.dy);
      node.x = nx;
      node.y = ny;
      validationDispatcher.dispatch(
        ModelChangeEvent(type: ChangeType.stencilMoved, id: node.id, data: {'x': nx, 'y': ny}),
        diagram,
      );
    }
  }

  void handleNodeLongPressStart(NodeStencil node, Offset details) {
    if (node.id != null) {
      activeSourceNodeId = node.id;
      connectionStart = details;
    }
  }

  void handleNodeLongPressEnd(Offset details) {
    if (activeSourceNodeId != null) {
      final targetNode = diagram.nodes.firstWhere(
        (n) => n.id != activeSourceNodeId && geometry.isPointInsideNode(details.dx, details.dy, n),
        orElse: () => diagram.nodes.first,
      );

      if (targetNode.id != activeSourceNodeId) {
        final newFlow = FlowStencil(
          id: 'flow-${DateTime.now().millisecondsSinceEpoch}',
          type: StencilType.dataFlow,
          sourceNodeId: activeSourceNodeId,
          targetNodeId: targetNode.id,
          x: 0,
          y: 0,
        );
        onFlowCreated(newFlow);
      }
      activeSourceNodeId = null;
      connectionStart = null;
    }
  }

  void handleContainerTap(ContainerStencil container) {
    if (lockManager.getLockState(container.id) == LockState.locked) return;

    selectedContainer = container;
    selectedNode = null;
  }

  void handleContainerDrag(ContainerStencil container, Offset details) {
    if (selectedContainer == container) {
      if (lockManager.getLockState(container.id) == LockState.locked) return;
      
      final (nx, ny) = geometry.snapToGrid(container.x + details.dx, container.y + details.dy);
      container.x = nx;
      container.y = ny;
      validationDispatcher.dispatch(
        ModelChangeEvent(type: ChangeType.stencilMoved, id: container.id, data: {'x': nx, 'y': ny}),
        diagram,
      );
    }
  }
}
