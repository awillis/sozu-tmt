import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';

/// Verifies the end-to-end validation pipeline with golden path templates.
void main() {
  print('=== End-to-End Verification of Validation Pipeline ===\n');

  // Load golden path templates
  final templatePath =
      '${Directory.current.path}/assets/templates/golden_path_templates.json';
  final content = File(templatePath).readAsStringSync();
  final templates = jsonDecode(content) as List;

  print('Loaded ${templates.length} golden path templates');

  // Extract diagrams from templates
  final diagrams = <Diagram>[];
  for (final template in templates) {
    final model = (template as Map)['model'] as Map;
    final diagramsList = (model['diagrams'] as List)
        .map((d) => d as Map)
        .toList();

    for (final diagramMap in diagramsList) {
      final diagram = Diagram.fromJson(diagramMap);
      diagrams.add(diagram);
      print(
          '  - ${diagram.name}: ${diagram.nodes.length} nodes, ${diagram.flows.length} flows');
    }
  }

  print('');
  print('=== Running Validation Dispatcher ===\n');

  // Create dispatcher and queue diagrams
  final dispatcher = ValidationDispatcher();
  for (final diagram in diagrams) {
    dispatcher.enqueue(dashboard: diagram);
  }

  // Start the dispatcher and collect results
  final results = <ValidationResult>[];
  dispatcher.onResult.listen((result) {
    results.add(result);
    print('  Result for ${result.diagramName}:');
    if (result.errors.isEmpty) {
      print('    ✓ No errors');
    } else {
      for (final error in result.errors) {
        print('    ✗ $error');
      }
    }
  });

  dispatcher.start();

  // Wait for all results
  Future.delayed(Duration(seconds: 5), () {
    if (results.length < diagrams.length) {
      print('  Warning: Only ${results.length}/${diagrams.length} results received');
    } else {
      print('\n=== All ${results.length} validations complete ===');
    }
  });

  // Wait a bit more to ensure async completion
  Future.delayed(Duration(seconds: 10), () {
    print('\n=== Verification Complete ===');
    print('Total diagrams validated: ${results.length}');
    print('Total errors: ${results.where((r) => r.errors.isNotEmpty).length}');

    // Clean up
    dispatcher.dispose();
    exit(0);
  });
}
