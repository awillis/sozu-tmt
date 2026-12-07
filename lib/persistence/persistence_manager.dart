import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';
import 'package:sozu_tmt/persistence/database_service.dart';

/// Coordinates the serialization and persistence of the Sozu domain model.
class PersistenceManager {
  static final PersistenceManager _instance = PersistenceManager();
  factory PersistenceManager() => _instance;
  PersistenceManager._internal();

  /// Use the provider for persistence operations.
  /// This can be switched between SQLiteProvider and WebLiteProvider.
  static PersistenceProvider _provider = SQLiteProvider();

  /// Initialize the manager with a specific provider.
  /// Use this to switch between Desktop and Web-Lite modes.
  static void initialize(PersistenceProvider provider) {
    _provider = provider;
  }

  final PersistenceProvider get provider => _provider;

  /// Saves the entire shared model to the underlying storage.
  Future<void> saveModel(SozuModel model) async {
    try {
      final modelId = await provider.saveModel(model);
      
      for (var diagram in model.diagrams) {
        final dId = diagram.id.toString();
        await provider.saveDiagram(modelId.toString(), diagram);
        await provider.saveNodes(dId, diagram.nodes);
        await provider.saveFlows(dId, diagram.flows);
        await provider.saveBoundaries(dId, diagram.boundaries);
        await provider.saveContainerStencils(dId, diagram.containerStencils);
      }
      debugPrint('Successfully saved Sozu model: ${model.name}');
    } catch (e, stack) {
      debugPrint('Error saving Sozu model: $e');
      debugPrint(stack.toString());
    }
  }

  /// Fetches all saved models from the database.
  Future<List<SozuModel>> getAllModels() async {
    final models = await provider.getAllModels();
    return models.map((m) => SozuModel(
      id: m['human_id'] as String,
      name: m['name'] as String,
      description: m['description'] as String?,
      diagrams: [], // Diagrams will be loaded when a specific model is selected
    )).toList();
  }

  /// Loads a Sozu model from the database based on its human-readable ID.
  Future<SozuModel?> loadModel(String humanId) async {
    try {
      final model = await provider.loadModel(humanId);
      if (model != null) {
        debugPrint('Successfully loaded Sozu model: ${model.name}');
      }
      return model;
    } catch (e, stack) {
      debugPrint('Error loading Sozu model: $e');
      debugPrint(stack.toString());
      return null;
    }
  }
}