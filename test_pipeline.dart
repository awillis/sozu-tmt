import 'dart:convert';
import 'dart:io';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';
import 'package:sozu_tmt/services/validation_engine.dart';

/// Verifies the end-to-end validation pipeline with golden path templates.
Future<void> main() async {
  print('=== End-to-End Verification of Validation Pipeline ===\n');

  final templatePath =
      '${Directory.current.path}/assets/templates/golden_path_templates.json';
  final content = File(templatePath).readAsStringSync();
  final templates = jsonDecode(content) as List<dynamic>;

  print('Loaded ${templates.length} golden path templates');

  final diagrams = <Diagram>[];
  for (final template in templates) {
    final model = (template as Map<String, dynamic>)['model'] as Map<String, dynamic>;
    final diagramsList = model['diagrams'] as List<dynamic>;

    for (final diagramMap in diagramsList) {
      final diagram = Diagram.fromJson(Map<String, dynamic>.from(diagramMap as Map));
      diagrams.add(diagram);
      print(
          '  - ${diagram.name}: ${diagram.nodes.length} nodes, ${diagram.flows.length} flows');
    }
  }

  print('\n=== Running Validation Dispatcher ===\n');

  final dispatcher = ValidationDispatcher(engine: SynchronousValidationEngine());
  var totalErrors = 0;

  final sub = dispatcher.results.listen((errors) {
    if (errors.isEmpty) {
      print('  ✓ No errors');
    } else {
      totalErrors += errors.length;
      for (final error in errors) {
        print('  ✗ $error');
      }
    }
  });

  for (final diagram in diagrams) {
    print('Validating ${diagram.name}...');
    await dispatcher.dispatch(
      ModelChangeEvent(type: ChangeType.stencilUpdated, id: diagram.id),
      diagram,
    );
  }

  await sub.cancel();
  dispatcher.dispose();

  print('\n=== Verification Complete ===');
  print('Total diagrams validated: ${diagrams.length}');
  print('Total errors: $totalErrors');
}
