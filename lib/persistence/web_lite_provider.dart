import 'dart:convert';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';

/// LocalStorage-based implementation of PersistenceProvider for Web-Lite mode.
/// This provides a zero-install experience for the TMT Open tool.
class WebLiteProvider implements PersistenceProvider {
  
  /// For now, using a simple in-memory map to simulate LocalStorage/IndexedDB.
  /// This will be replaced with actual browser storage APIs in the next iteration.
  static final Map<String, String> _storage = {};

  @override
  Future<int> saveModel(SozuModel model) async {
    final modelId = FarmHash.hash64(model.id);
    _storage[model.humanId] = jsonEncode({
      'db_id': modelId,
      'human_id': model.humanId,
      'name': model.name,
      'description': model.description,
      'diagrams': model.diagrams.map((d) => d.toJson()).toList(),
      'classification': model.classification.toMap(),
    });
    return modelId;
  }

  @override
  Future<SozuModel?> loadModel(String humanId) async {
    final data = _storage[humanId];
    if (data == null) return null;
    
    final map = jsonDecode(data) as Map<String, dynamic>;
    return SozuModel.fromJson(map);
  }

  @override
  Future<List<SozuModel>> getAllModels() async {
    return _storage.entries.map((e) {
      final map = jsonDecode(e.value) as Map<String, dynamic>;
      return SozuModel.fromJson(map);
    }).toList();
  }

  @override
  Future<void> saveDiagram(String modelId, Diagram diagram) async {
    // Simplified: For Web-Lite, we might just embed diagrams in the model 
    // or handle them as separate keys.
  }

  @override
  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes) async {
    // Placeholder
  }

  @override
  Future<void> saveFlows(String diagramId, List<FlowStencil> flows) async {
    // Placeholder
  }

  @override
  Future<void> saveBoundaries(String diagramId, List<BoundaryStencil> boundaries) async {
    // Placeholder
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> settings) async {
    // Placeholder
  }

  @override
  Future<Map<String, dynamic>?> loadSettings() async {
    return null;
  }

  @override
  Future<void> deleteModel(String humanId) async {
    _storage.remove(humanId);
  }

  @override
  Future<void> dispose() async {
    // No-op for LocalStorage
  }
}