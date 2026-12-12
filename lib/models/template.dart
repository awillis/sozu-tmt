import 'package:sozu_tmt/models/sozu_model.dart';

/// Represents a pre-defined "Golden Path" or template for a security model.
class Template {
  final String id;
  final String name;
  final String description;
  final SozuModel model;

  const Template({
    required this.id,
    required this.name,
    required this.description,
    required this.model,
  });

  factory Template.fromJson(Map<String, dynamic> json) {
    return Template(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      model: SozuModel.fromJson(
        Map<String, dynamic>.from(json['model'] as Map),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'model': model.toJson(),
      };
}
