import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';
import 'package:sozu_tmt/persistence/platform_persistence.dart';

/// Coordinates the serialization and persistence of the Sozu domain model.
class PersistenceManager {
  static final PersistenceManager _instance = PersistenceManager._();
  factory PersistenceManager() => _instance;
  PersistenceManager._();

  static PersistenceProvider _provider = createPlatformPersistenceProvider();

  /// Initialize the manager with a specific provider.
  static void initialize(PersistenceProvider provider) {
    _provider = provider;
  }

  PersistenceProvider get provider => _provider;

  /// Saves the entire model to the underlying storage and returns its DB ID.
  Future<int?> saveModel(SozuModel model) async {
    try {
      final modelId = await provider.saveModel(model);

      for (final diagram in model.diagrams) {
        final diagDbId = await provider.saveDiagram(modelId.toString(), diagram);
        final dId = diagDbId.toString();
        await provider.saveNodes(dId, diagram.nodes);
        await provider.saveFlows(dId, diagram.flows);
        await provider.saveBoundaries(dId, diagram.boundaries);
        await provider.saveContainerStencils(dId, diagram.containerStencils);
      }
      debugPrint('Successfully saved Sozu model: ${model.name}');
      return modelId;
    } catch (e, stack) {
      debugPrint('Error saving Sozu model: $e');
      debugPrint(stack.toString());
      return null;
    }
  }

  /// Fetches all saved models from storage.
  Future<List<SozuModel>> getAllModels() async {
    return provider.getAllModels();
  }

  /// Loads a Sozu model from storage based on its human-readable ID.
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
