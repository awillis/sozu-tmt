import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/widgets/diagram_canvas.dart';
import 'package:sozu_tmt/widgets/policy_overlay.dart';

void main() {
  testWidgets('PolicyOverlay renders violations and hides when empty', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [PolicyOverlay(errors: [])],
          ),
        ),
      ),
    );
    expect(find.textContaining('Policy Violations'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [PolicyOverlay(errors: ['Flow f1 is missing a source node.'])],
          ),
        ),
      ),
    );
    expect(find.textContaining('Flow f1 is missing a source node.'), findsOneWidget);
  });

  testWidgets('DiagramCanvas renders nodes without layout errors', (tester) async {
    final diagram = Diagram(
      id: 'd-ui',
      name: 'UI Test Diagram',
      nodes: [
        NodeStencil.server(id: 'n1', name: 'Gateway', x: 80, y: 80),
        NodeStencil.database(id: 'n2', name: 'Primary DB', x: 280, y: 80),
      ],
      flows: [
        FlowStencil.dataFlow(id: 'f1', sourceNodeId: 'n1', targetNodeId: 'n2'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiagramCanvas(
            diagram: diagram,
            onFlowCreated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gateway'), findsOneWidget);
    expect(find.text('Primary DB'), findsOneWidget);
  });
}
