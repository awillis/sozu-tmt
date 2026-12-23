import 'package:material_ui/material_ui.dart' hide LockState;
import 'package:sozu_tmt/models/lock_state.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';
import 'package:sozu_tmt/services/lock_manager.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';

/// Handles all user interactions for the Sozu Diagram, including selection,
/// dragging, and connection creation. Notifies listeners on state changes.
class InteractionHandler extends ChangeNotifier {
  Diagram diagram;
  final ValueChanged<FlowStencil> onFlowCreated;
  final GeometryEngine geometry;
  final LockManager lockManager;
  final ValidationDispatcher validationDispatcher;

  InteractionHandler({
    required this.diagram,
    required this.onFlowCreated,
    required this.geometry,
    LockManager? lockManager,
    required this.validationDispatcher,
  }) : lockManager = lockManager ?? LockManager();

  NodeStencil? selectedNode;
  ContainerStencil? selectedContainer;
  String? activeSourceNodeId;
  Offset? connectionEnd;

  /// Updates the active diagram reference when the widget switches diagrams.
  void updateDiagram(Diagram nextDiagram) {
    if (diagram.id != nextDiagram.id) {
      selectedNode = null;
      selectedContainer = null;
      activeSourceNodeId = null;
      connectionEnd = null;
    }
    diagram = nextDiagram;
    notifyListeners();
  }

  void clearSelection() {
    if (selectedNode != null || selectedContainer != null) {
      selectedNode = null;
      selectedContainer = null;
      notifyListeners();
    }
  }

  void handleNodeTap(NodeStencil node) {
    if (lockManager.getLockState(node.id) == LockState.locked) return;

    selectedNode = node;
    selectedContainer = null;
    notifyListeners();
  }

  void handleNodeDrag(NodeStencil node, Offset delta) {
    if (lockManager.getLockState(node.id) == LockState.locked) return;

    selectedNode = node;
    selectedContainer = null;
    node.x = (node.x + delta.dx).clamp(0.0, double.infinity);
    node.y = (node.y + delta.dy).clamp(0.0, double.infinity);
    notifyListeners();
  }

  void handleNodeDragEnd(NodeStencil node) {
    if (lockManager.getLockState(node.id) == LockState.locked) return;

    final (nx, ny) = geometry.snapToGrid(node.x, node.y);
    node.x = nx;
    node.y = ny;
    notifyListeners();

    validationDispatcher.dispatch(
      ModelChangeEvent(
        type: ChangeType.stencilMoved,
        id: node.id,
        data: {'x': nx, 'y': ny},
      ),
      diagram,
    );
  }

  void handleNodeLongPressStart(NodeStencil node, Offset canvasPosition) {
    if (lockManager.getLockState(node.id) == LockState.locked) return;

    activeSourceNodeId = node.id;
    connectionEnd = canvasPosition;
    notifyListeners();
  }

  void handleNodeLongPressUpdate(Offset canvasPosition) {
    if (activeSourceNodeId == null) return;

    connectionEnd = canvasPosition;
    notifyListeners();
  }

  void handleNodeLongPressEnd(Offset canvasPosition) {
    final sourceId = activeSourceNodeId;
    if (sourceId == null) return;

    NodeStencil? targetNode;
    for (final node in diagram.nodes) {
      if (node.id != sourceId &&
          geometry.isPointInsideNode(
              canvasPosition.dx, canvasPosition.dy, node)) {
        targetNode = node;
        break;
      }
    }

    if (targetNode != null) {
      final newFlow = FlowStencil(
        id: 'flow-${DateTime.now().millisecondsSinceEpoch}',
        type: StencilType.dataFlow,
        name: 'Data Flow',
        sourceNodeId: sourceId,
        targetNodeId: targetNode.id,
        x: (canvasPosition.dx),
        y: (canvasPosition.dy),
      );
      onFlowCreated(newFlow);
      validationDispatcher.dispatch(
        ModelChangeEvent(type: ChangeType.flowAdded, id: newFlow.id),
        diagram,
      );
    }

    activeSourceNodeId = null;
    connectionEnd = null;
    notifyListeners();
  }

  void handleContainerTap(ContainerStencil container) {
    if (lockManager.getLockState(container.id) == LockState.locked) return;

    selectedContainer = container;
    selectedNode = null;
    notifyListeners();
  }

  void handleContainerDrag(ContainerStencil container, Offset delta) {
    if (lockManager.getLockState(container.id) == LockState.locked) return;

    selectedContainer = container;
    selectedNode = null;
    container.x = (container.x + delta.dx).clamp(0.0, double.infinity);
    container.y = (container.y + delta.dy).clamp(0.0, double.infinity);
    notifyListeners();
  }

  void handleContainerDragEnd(ContainerStencil container) {
    if (lockManager.getLockState(container.id) == LockState.locked) return;

    final (nx, ny) = geometry.snapToGrid(container.x, container.y);
    container.x = nx;
    container.y = ny;
    notifyListeners();

    validationDispatcher.dispatch(
      ModelChangeEvent(
        type: ChangeType.stencilMoved,
        id: container.id,
        data: {'x': nx, 'y': ny},
      ),
      diagram,
    );
  }
}
