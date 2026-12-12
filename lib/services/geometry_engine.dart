import 'dart:math';
import 'package:sozu_tmt/models/sozu_model.dart';

/// Engine for all geometric calculations related to the Sozu Diagram.
/// Handles grid snapping, collision detection, and distance-based logic.
class GeometryEngine {
  static const double gridSpacing = 40.0;
  static const double nodeWidth = 100.0;
  static const double nodeHeight = 60.0;
  static const double containerWidth = 200.0;
  static const double containerHeight = 150.0;

  /// Snaps a single coordinate to the nearest grid point.
  double snap(double value) {
    return (value / gridSpacing).round() * gridSpacing;
  }

  /// Snaps a 2D coordinate to the nearest grid point.
  (double, double) snapToGrid(double x, double y) {
    return (snap(x), snap(y));
  }

  /// Checks if a local point is within a rectangle of [width] x [height] at origin.
  bool isPointInside(double x, double y, double width, double height) {
    return x >= 0 && x <= width && y >= 0 && y <= height;
  }

  /// Checks if a canvas-space point ([x], [y]) is within the bounds of [node].
  bool isPointInsideNode(double x, double y, NodeStencil node) {
    return x >= node.x &&
        x <= node.x + nodeWidth &&
        y >= node.y &&
        y <= node.y + nodeHeight;
  }

  /// Calculates the center start point for a flow leaving [node].
  (double, double) getFlowStart(NodeStencil node) {
    return (node.x + nodeWidth / 2, node.y + nodeHeight / 2);
  }

  /// Calculates the center end point for a flow entering [node].
  (double, double) getFlowEnd(NodeStencil node) {
    return (node.x + nodeWidth / 2, node.y + nodeHeight / 2);
  }

  /// Calculates "magnetic pull" coordinates.
  /// Returns the snapped coordinates of the nearest node if within threshold.
  (double, double)? getMagneticPull(
    double x,
    double y,
    List<NodeStencil> nodes, {
    double threshold = 100.0,
  }) {
    double minDistance = threshold;
    (double, double)? nearestPoint;

    for (final node in nodes) {
      final (nx, ny) = snapToGrid(node.x, node.y);
      final dist = distance(x, y, nx, ny);

      if (dist < minDistance) {
        minDistance = dist;
        nearestPoint = (nx, ny);
      }
    }

    return nearestPoint;
  }

  /// Calculates the Euclidean distance between two points.
  double distance(double x1, double y1, double x2, double y2) {
    return sqrt(pow(x1 - x2, 2) + pow(y1 - y2, 2));
  }
}
