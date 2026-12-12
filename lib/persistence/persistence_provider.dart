import 'package:sozu_tmt/models/sozu_model.dart';

/// Abstract contract for all persistence backends.
abstract class PersistenceProvider {
  /// Saves a model to the underlying storage.
  /// Returns the unique integer ID of the saved model.
  Future<int> saveModel(SozuModel model);

  /// Loads a model from the underlying storage by its human-readable ID.
  Future<SozuModel?> loadModel(String humanId);

  /// Loads all models from the underlying storage.
  Future<List<SozuModel>> getAllModels();

  /// Deletes a model from the underlying storage.
  Future<void> deleteModel(String humanId);

  /// Loads application settings (e.g., themes, last used units).
  Future<Map<String, dynamic>?> loadSettings();

  /// Saves application settings.
  Future<void> saveSettings(Map<String, dynamic> settings);

  /// Closes the persistence connection (e.g., closing a database).
  Future<void> dispose();

  /// Saves a diagram and its components to the underlying storage.
  Future<int> saveDiagram(String modelId, Diagram diagram);
  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes);
  Future<void> saveFlows(String diagramId, List<FlowStencil> flows);
  Future<void> saveBoundaries(String diagramId, List<BoundaryStencil> boundaries);
  Future<void> saveContainerStencils(
    String diagramId,
    List<ContainerStencil> containerStencils,
  );
}
