import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/models/template.dart';
import 'package:sozu_tmt/services/template_loader.dart';

void main() {
  group('SozuModel & Template JSON parsing', () {
    test('parses all bundled golden path reference models without error', () {
      for (final assetPath in TemplateLoader.templateAssetPaths) {
        final file = File(assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing $assetPath');

        final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final template = Template.fromJson(raw);

        expect(template.id, isNotEmpty);
        expect(template.name, isNotEmpty);
        expect(template.model.diagrams, isNotEmpty);
        expect(template.model.diagrams.first.nodes, isNotEmpty);
      }
    });

    test('round-trips SozuModel through toJson and fromJson cleanly', () {
      final original = SozuModel(
        dbId: 7,
        humanId: 'model-1',
        name: 'Test Model',
        description: 'Sample description',
        diagrams: [
          Diagram(
            id: 'd1',
            name: 'Main',
            nodes: [
              NodeStencil.server(id: 'n1', name: 'API', x: 80, y: 120),
              NodeStencil.database(id: 'n2', name: 'Postgres', x: 320, y: 120),
            ],
            flows: [
              FlowStencil.dataFlow(
                id: 'f1',
                sourceNodeId: 'n1',
                targetNodeId: 'n2',
              ),
            ],
            boundaries: [
              BoundaryStencil.perimeter(id: 'b1', name: 'VPC', x: 40, y: 40),
            ],
          ),
        ],
      );

      final roundTripped = SozuModel.fromJson(original.toJson());
      expect(roundTripped.humanId, 'model-1');
      expect(roundTripped.diagrams.length, 1);
      expect(roundTripped.diagrams.first.nodes.length, 2);
      expect(roundTripped.diagrams.first.nodes[1].type, StencilType.database);
      expect(roundTripped.diagrams.first.flows.first.sourceNodeId, 'n1');
      expect(roundTripped.diagrams.first.boundaries.first.id, 'b1');
    });

    test('deepCopy creates independent mutable lists', () {
      final model = SozuModel(
        humanId: 'base',
        name: 'Base',
        diagrams: [Diagram(id: 'd1', name: 'D1')],
      );
      final clone = model.deepCopy();

      clone.addNode('d1', NodeStencil.server(id: 'n1'));
      expect(clone.diagrams.first.nodes.length, 1);
      expect(model.diagrams.first.nodes.length, 0);
    });
  });
}
