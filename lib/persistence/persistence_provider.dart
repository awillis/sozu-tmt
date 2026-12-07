import 'dart:convert';
import 'package:sozu_tmt/models/sozu_model.dart';

/// Abstract contract for all persistence backends.
abstract class PersistenceProvider {
  /// Saves a model to the underlying storage.
  /// Returns the unique integer ID of the saved model.
  Future<int> saveModel(SozuModel model) async;

  /// Loads a model from the underlying storage by its human-readable ID.
  Future<SozuModel?> loadModel(String humanId) async;

  /// Loads all models from the underlying storage.
  Future<List<SozuModel>> getAllModels() async;

  /// Deletes a model from the underlying storage.
  Future<void> deleteModel(String humanId) async;

  /// Saves and loads application settings (e.g., themes, last used units).
  /// Returns a map of settings or null if none exist.
  Future<Map<String, dynamic>?> loadSettings() async;

  /// Saves application settings.
  Future<void> saveSettings(Map<String, dynamic> settings) async;

  /// Closes the persistence connection (e.g., closing a database).
  Future<void> dispose() async;

  /// Saves a diagram and its components to the underlying storage.
  Future<int> saveDiagram(String modelId, Diagram diagram) async;
  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes) async;
  Future<void> saveFlows(String diagramId, List<FlowStencil> flows) async;
  Future<void> saveBoundaries(String diagramId, List<BoundaryStencil> boundaries) async;
  Future<void> saveContainerStencils(String diagramId, List<ContainerStencil> containerStencils) async;
}