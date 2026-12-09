import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';

/// Engine for all geometric calculations related to the Sozu Diagram.
/// Handles grid snapping, collision detection, and distance-based logic.
class GeometryEngine {
  static const double gridSpacing = 40.0;

  /// Snaps a single coordinate to the nearest grid point.
  double snap(double value) {
    return (value / gridSpacing).floor() * gridSpacing;
  }

  /// Snaps a 2D coordinate to the nearest grid point.
  (double, double) snapToGrid(double x, double y) {
    return (snap(x), snap(y));
  }

  /// Checks if a point is within the bounds of a stencil.
  bool isPointInside(double x, double y, double width, double height) {
    return x >= 0 && x <= width && y >= 0 && y <= height;
  }

  /// Checks if a point is within the bounds of a specific NodeStencil.
  bool isPointInsideNode(double x, double y, NodeStencil node) {
    // Using hardcoded dimensions for now as they are currently constant in the UI
    return isPointInside(x, y, 100.0, 60.0);
  }

  /// Calculates the start and end points for a flow between two nodes.
  /// Usually centered between the nodes.
  (double, double) getFlowStart(NodeStencil node) {
    return (node.x + 50.0, node.y + 30.0);
  }

  (double, double) getFlowEnd(NodeStencil node) {
    return (node.x + 50.0, node.y + 30.0);
  }

  /// Calculates "magnetic pull" coordinates. 
  /// Returns the snapped coordinates of the nearest node if within a certain threshold.
  (double, double)? getMagneticPull(double x, double y, List<NodeStencil> nodes) {
    double minDistance = 100.0; // Threshold for magnetic pull
    (double, double)? nearestPoint;

    for (var node in nodes) {
      final (nx, ny) = GeometryEngine.snapToGrid(node.x, node.y);
      final distance = sqrt(pow(x - nx, 2) + pow(y - ny, 2));
      
      if (distance < minDistance) {
        minDistance = distance;
        nearestPoint = (nx, ny);
      }
    }

    return nearestPoint;
  }

  /// Calculates the distance between two points.
  double distance(double x1, double y1, double x2, double y2) {
    return sqrt(pow(x1 - x2, 2) + pow(y1 - y2, 2));
  }
}