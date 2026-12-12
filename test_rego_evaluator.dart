import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

Future<void> main() async {
  final pii = const DataClassification(0)
      .copyWith(sensitivity: 3)
      .withCaveat(DataClassification.caveatPii);

  final diagram = Diagram(
    id: 'test-diagram',
    name: 'Rego Test Diagram',
    nodes: [
      NodeStencil(
        id: 'node1',
        type: StencilType.database,
        name: 'PII DB',
        classification: pii,
      ),
      NodeStencil.client(id: 'node2', name: 'Public Client'),
      NodeStencil.server(id: 'node3', name: 'Node 3'),
      NodeStencil.server(id: 'node4', name: 'Node 4'),
    ],
    flows: [
      FlowStencil.dataFlow(
        id: 'flow1',
        sourceNodeId: 'node1',
        targetNodeId: 'node2',
      ),
      FlowStencil.dataFlow(
        id: 'flow2',
        sourceNodeId: '',
        targetNodeId: 'node3',
      ),
      FlowStencil.dataFlow(
        id: 'flow3',
        sourceNodeId: 'node4',
        targetNodeId: '',
      ),
    ],
    boundaries: [
      BoundaryStencil.perimeter(id: 'vpc1', name: 'VPC1'),
    ],
  );

  final evaluator = RegoEvaluator();
  final regoErrors = await evaluator.evaluate(diagram);
  final structuralErrors = PolicyValidator.validate(diagram);
  final errors = {...regoErrors, ...structuralErrors}.toList();

  print('sozu-core bridge available: ${SozuCoreBridge.instance.isAvailable}');
  print('Errors found: ${errors.length}');
  for (final error in errors) {
    print('  - $error');
  }

  assert(
    errors.any((e) => e.contains('missing a source node')),
    'Expected error about missing source node',
  );
  assert(
    errors.any((e) => e.contains('missing a target node')),
    'Expected error about missing target node',
  );

  print('\nAll assertions passed!');
}
