import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/models/template.dart';

/// Service for fetching and populating Sozu models from predefined templates.
class TemplateLoader {
  /// Fetches all available Golden Path templates from assets.
  static Future<List<Template>> fetchTemplates() async {
    final templates = [
      'assets/reference_models/gp_basic_vpc.json',
      'assets/reference_models/gp_cloud_storage.json',
      'assets/reference_models/gp_high_availability_web.json',
      'assets/reference_models/gp_secure_data_warehouse.json',
      'assets/reference_models/gp_edge_computing_node.json',
    ];

    List<Template> loadedTemplates = [];
    for (var path in templates) {
      try {
        final String content = await rootBundle.loadString(path);
        final Map<String, dynamic> json = json.decode(content);
        loadedTemplates.add(Template.fromJson(json));
      } catch (e) {
        debugPrint('Error loading template from $path: $e');
      }
    }

    // Simulate network delay (optional, but kept for consistency)
    await Future.delayed(const Duration(milliseconds: 500));
    return loadedTemplates;
  }

  /// Populates the current Sozu model with a template.
  static Future<void> applyTemplate(SozuModel model, Template template) async {
    model.diagrams = template.model.diagrams;
    model.name = template.model.name;
    model.description = template.model.description;
    // We might want to keep the humanId or update it
    model.humanId = template.model.humanId;
    debugPrint('Applied template: ${template.name}');
  }
}
