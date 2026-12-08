import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/policy_validator.dart';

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
  NodeStencil? _selectedNode;
  ContainerStencil? _selectedContainer;

  // Dragging state
  bool _isDragging = false;

  // Connection state
  String? _activeSourceNodeId;
  Offset? _connectionStart;

  List<String> _validationErrors = [];

  @override
  void initState() {
    super.initState();
    _runValidation();
  }

  void _runValidation() {
    setState(() {
      _validationErrors = PolicyValidator.validate(widget.diagram);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Stack(
        children: [
          // Validation Overlay
          if (_validationErrors.isNotEmpty)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.all(8),
                color: Colors.red.withOpacity(0.8),
                child: Text(
                  'Policy Violations: ${_validationErrors.join(", ")}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          // Draw Boundaries
          ...widget.diagram.boundaries.map((boundary) => _drawBoundary(boundary)),

          // Draw Container Stencils (as rectangles)
          ...widget.diagram.containerStencils.map((container) => _drawContainer(container)),

          // Draw Flows
          ...widget.diagram.flows.map((flow) => _drawFlow(flow)),

          // Draw Active Connection Preview
          if (_activeSourceNodeId != null && _connectionStart != null)
            _drawPreviewFlow(),

          // Draw Nodes
          ...widget.diagram.nodes.map((node) => _drawNode(node)),
        ],
      ),
    );
  }

  Widget _drawNode(NodeStencil node) {
    // Snapping to 40px grid
    final double snappedX = (node.x / 40).floor() * 40;
    final double snappedY = (node.y / 40).floor() * 40;

    return Positioned(
      left: snappedX,
      top: snappedY,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedNode = node;
            _selectedContainer = null;
          });
        },
        onHorizontalDragUpdate: (details) {
          if (_selectedNode == node) {
            setState(() {
              node.x = ((node.x + details.dx) / 40).floor() * 40;
              node.y = ((node.y + details.dy) / 40).floor() * 40;
            });
            _runValidation();
          }
        },
        onVerticalDragUpdate: (details) {
          if (_selectedNode == node) {
            setState(() {
              node.x = ((node.x + details.dx) / 40).floor() * 40;
              node.y = ((node.y + details.dy) / 40).floor() * 40;
            });
            _runValidation();
          }
        },
        onLongPressStart: (details) {
          if (node.id != null) {
            setState(() {
              _activeSourceNodeId = node.id;
              _connectionStart = details.globalPosition;
            });
          }
        },
        onLongPressEnd: (details) {
          if (_activeSourceNodeId != null) {
            final targetNode = widget.diagram.nodes.firstWhere(
              (n) => n.id != _activeSourceNodeId && _isNodeUnderPoint(n, details.globalPosition),
              orElse: () => widget.diagram.nodes.first,
            );
            
            if (targetNode.id != _activeSourceNodeId) {
              final newFlow = FlowStencil(
                id: 'flow-${DateTime.now().millisecondsSinceEpoch}',
                type: StencilType.dataFlow,
                sourceNodeId: _activeSourceNodeId,
                targetNodeId: targetNode.id,
                x: 0,
                y: 0,
              );
              widget.onFlowCreated(newFlow);
              _runValidation();
            }
            
            setState(() {
              _activeSourceNodeId = null;
              _connectionStart = null;
            });
          }
        },
        child: Container(
          width: 100,
          height: 60,
          decoration: BoxDecoration(
            color: _selectedNode == node ? Colors.indigo.shade100 : Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _selectedNode == node ? Colors.indigo : Colors.indigo.shade700,
              width: _selectedNode == node ? 3 : 2,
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

  bool _isNodeUnderPoint(NodeStencil node, Offset point) {
    final double snappedX = (node.x / 40).floor() * 40;
    final double snappedY = (node.y / 40).floor() * 40;
    return point.dx >= snappedX && 
           point.dx <= snappedX + 100 && 
           point.dy >= snappedY && 
           point.dy <= snappedY + 60;
  }

  Widget _drawFlow(FlowStencil flow) {
    final source = widget.diagram.nodes.firstWhere((n) => n.id == flow.sourceNodeId);
    final target = widget.diagram.nodes.firstWhere((n) => n.id == flow.targetNodeId);

    // Calculate center points
    final double startX = source.x + 50;
    final double startY = source.y + 30;
    final double endX = target.x + 50;
    final double endY = target.y + 30;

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
    final source = widget.diagram.nodes.firstWhere((n) => n.id == _activeSourceNodeId);
    final double startX = source.x + 50;
    final double startY = source.y + 30;
    
    final double endX = _connectionStart!.dx;
    final double endY = _connectionStart!.dy;
    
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
    final double snappedX = (boundary.x / 40).floor() * 40;
    final double snappedY = (boundary.y / 40).floor() * 40;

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
    final double snappedX = (container.x / 40).floor() * 40;
    final double snappedY = (container.y / 40).floor() * 40;

    return Positioned(
      left: snappedX,
      top: snappedY,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedContainer = container;
            _selectedNode = null;
          });
        },
        onHorizontalDragUpdate: (details) {
          if (_selectedContainer == container) {
            setState(() {
              container.x = ((container.x + details.dx) / 40).floor() * 40;
              container.y = ((container.y + details.dy) / 40).floor() * 40;
            });
          }
        },
        onVerticalDragUpdate: (details) {
          if (_selectedContainer == container) {
            setState(() {
              container.x = ((container.x + details.dx) / 40).floor() * 40;
              container.y = ((container.y + details.dy) / 40).floor() * 40;
            });
          }
        },
        child: Container(
          width: 200,
          height: 150,
          decoration: BoxDecoration(
            border: Border.all(
              color: _selectedContainer == container ? Colors.green : Colors.green,
              width: _selectedContainer == container ? 3 : 2,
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
