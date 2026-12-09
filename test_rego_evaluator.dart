import 'dart:convert';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/models/sozu_model.dart';

void main() async {
  // Create a test diagram with some flows and VPCs
  final diagram = Diagram(
    flows: [
      Flow(
        id: 'flow1',
        source_node_id: 'node1',
        target_node_id: 'node2',
        type: 'data',
      ),
      Flow(
        id: 'flow2',
        source_node_id: '',
        target_node_id: 'node3',
        type: 'data',
      ),
      Flow(
        id: 'flow3',
        source_node_id: 'node4',
        target_node_id: '',
        type: 'data',
      ),
    ],
    boundaries: [
      Vpc(
        id: 'vpc1',
        name: 'VPC1',
        type: 'VPC',
        subnets: ['subnet1', 'subnet2'],
      ),
      Vpc(
        id: 'vpc2',
        name: 'VPC2',
        type: 'VPC',
        subnets: [],
      ),
    ],
  );

  // Test the RegoEvaluator
  final evaluator = RegoEvaluator();
  final errors = await evaluator.evaluate(diagram);

  print('Errors found: ${errors.length}');
  for (final error in errors) {
    print('  - $error');
  }

  // Verify expected errors
  assert(errors.length >= 3, 'Expected at least 3 errors (empty source, empty target, empty VPC subnets)');
  assert(errors.any((e) => e.contains('missing a source node')), 'Expected error about missing source node');
  assert(errors.any((e) => e.contains('missing a target node')), 'Expected error about missing target node');
  assert(errors.any((e) => e.contains('must have at least one subnet')), 'Expected error about VPC subnets');

  print('\nAll assertions passed!');
}
