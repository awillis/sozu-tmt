import 'package:flutter_test/flutter_test.dart';
import 'package:sozu_tmt/models/lock_state.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/geometry_engine.dart';
import 'package:sozu_tmt/services/lock_manager.dart';

void main() {
  group('GeometryEngine', () {
    final geometry = GeometryEngine();

    test('snap rounds to nearest 40px grid intersection', () {
      expect(geometry.snap(0), 0);
      expect(geometry.snap(19), 0);
      expect(geometry.snap(21), 40);
      expect(geometry.snap(61), 80);
    });

    test('isPointInsideNode checks coordinates relative to node position', () {
      final node = NodeStencil.server(id: 'n1', x: 200, y: 120);

      expect(geometry.isPointInsideNode(250, 150, node), isTrue);
      expect(geometry.isPointInsideNode(10, 10, node), isFalse);
      expect(geometry.isPointInsideNode(301, 150, node), isFalse);
    });

    test('getMagneticPull returns nearest snapped node within threshold', () {
      final nodes = [
        NodeStencil.server(id: 'n1', x: 80, y: 80),
        NodeStencil.server(id: 'n2', x: 400, y: 400),
      ];

      expect(geometry.getMagneticPull(90, 95, nodes), (80.0, 80.0));
      expect(geometry.getMagneticPull(250, 250, nodes), isNull);
    });
  });

  group('LockManager', () {
    setUp(() => LockManager().clearAllLocks());

    test('acquires and releases locks for new stencils', () {
      final manager = LockManager();

      expect(manager.getLockState('node-1'), LockState.available);
      expect(manager.acquireLock('node-1'), isTrue);
      expect(manager.getLockState('node-1'), LockState.locked);
      expect(manager.acquireLock('node-1'), isFalse);

      manager.releaseLock('node-1');
      expect(manager.getLockState('node-1'), LockState.available);
    });
  });
}
