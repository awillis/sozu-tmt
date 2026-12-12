import 'dart:convert';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/farm_hash.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';

/// In-memory / browser-compatible implementation of [PersistenceProvider] for Web-Lite mode.
class WebLiteProvider implements PersistenceProvider {
  static final Map<String, String> _storage = {};
  static Map<String, dynamic>? _settings;

  @override
  Future<int> saveModel(SozuModel model) async {
    final modelId = FarmHash.hash64(model.humanId);
    final payload = model.toJson();
    payload['dbId'] = modelId;
    _storage[model.humanId] = jsonEncode(payload);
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
    return _storage.values.map((raw) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return SozuModel.fromJson(map);
    }).toList();
  }

  @override
  Future<int> saveDiagram(String modelId, Diagram diagram) async {
    return FarmHash.hash64(diagram.id);
  }

  @override
  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes) async {}

  @override
  Future<void> saveFlows(String diagramId, List<FlowStencil> flows) async {}

  @override
  Future<void> saveBoundaries(
      String diagramId, List<BoundaryStencil> boundaries) async {}

  @override
  Future<void> saveContainerStencils(
      String diagramId, List<ContainerStencil> containerStencils) async {}

  @override
  Future<void> saveSettings(Map<String, dynamic> settings) async {
    _settings = Map<String, dynamic>.from(settings);
  }

  @override
  Future<Map<String, dynamic>?> loadSettings() async {
    return _settings != null ? Map<String, dynamic>.from(_settings!) : null;
  }

  @override
  Future<void> deleteModel(String humanId) async {
    _storage.remove(humanId);
  }

  @override
  Future<void> dispose() async {}
}
