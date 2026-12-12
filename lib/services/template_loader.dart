import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/models/template.dart';

/// Service for fetching and populating Sozu models from predefined templates.
class TemplateLoader {
  static const List<String> templateAssetPaths = [
    'assets/reference_models/gp_basic_vpc.json',
    'assets/reference_models/gp_cloud_storage.json',
    'assets/reference_models/gp_high_availability_web.json',
    'assets/reference_models/gp_secure_data_warehouse.json',
    'assets/reference_models/gp_edge_computing_node.json',
  ];

  /// Fetches all available Golden Path templates from bundled assets.
  static Future<List<Template>> fetchTemplates() async {
    final loadedTemplates = <Template>[];

    for (final path in templateAssetPaths) {
      try {
        final content = await rootBundle.loadString(path);
        final json = jsonDecode(content) as Map<String, dynamic>;
        loadedTemplates.add(Template.fromJson(json));
      } catch (e) {
        debugPrint('Error loading template from $path: $e');
      }
    }

    return loadedTemplates;
  }

  /// Populates [model] with a deep copy of [template]'s architecture.
  static Future<void> applyTemplate(SozuModel model, Template template) async {
    final copy = template.model.deepCopy();
    model.diagrams = copy.diagrams;
    model.name = copy.name;
    model.description = copy.description;
    model.humanId = copy.humanId;
    model.policies = copy.policies;
    model.classification = copy.classification;
    model.markDirty();
    debugPrint('Applied template: ${template.name}');
  }
}
