import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:async';
import 'package:sozu_tmt/persistence/persistence_manager.dart';
import 'package:sozu_tmt/models/data_classification.dart';

/// Sozu domain model types used by the desktop app.
/// These mirror the Rust core domain model.
enum StencilType {
  server,
  client,
  database,
  application,
  service,
  firewall,
  boundary,
  dataFlow,
  controlFlow,
  perimeter,
  crossBoundary,
  external,
  external_service,
}

/// Attributes for a stencil object on the diagram
abstract class StencilAttributes {
  final String name;
  final String description;
  final Map<String, dynamic> custom;
  final DataClassification classification;
  final LockState lockState;

  StencilAttributes({
    required this.name,
    this.description = '',
    this.custom = const {},
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  });

  Map<String, dynamic> toJson();
}

/// A node stencil object on the diagram
class NodeStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  final List<String> authorizedUsers;
  final Map<String, dynamic> meta;
  double x;
  double y;

  NodeStencil({
    required this.id,
    required this.type,
    this.authorizedUsers = const [],
    this.meta = const {},
    this.name,
    this.description,
    this.x = 0.0,
    this.y = 0.0,
    this.custom,
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  });


  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString(),
        'authorizedUsers': authorizedUsers.map((e) => e).toList(),
        'meta': meta,
        'name': name,
        'description': description,
        'x': x,
        'y': y,
        'custom': custom,
        'classification': classification.toMap(),
        'lockState': lockState.toString(),
      };

  factory NodeStencil.server({
    required String id,
    String name = 'Server',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.server,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.client({
    required String id,
    String name = 'Client',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.client,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.database({
    required String id,
    String name = 'Database',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.database,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.application({
    required String id,
    String name = 'Application',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.application,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.service({
    required String id,
    String name = 'Service',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.service,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.firewall({
    required String id,
    String name = 'Firewall',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return NodeStencil(
      id: id,
      type: StencilType.firewall,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory NodeStencil.fromJson(Map<String, dynamic> json) {
    return NodeStencil(
      id: json['id'] as String,
      type: StencilType.values.firstWhere(
        (e) => e.toString() == (json['type'] as String),
        orElse: () => StencilType.server,
      ),
      authorizedUsers: (json['authorizedUsers'] as String).split(',').where((s) => s.isNotEmpty).toList(),
      meta: json['meta'] as Map<String, dynamic> ?? const {},
      name: json['name'] as String?,
      description: json['description'] as String?,
      x: (json['x'] as num).double,
      y: (json['y'] as num).double,
      custom: json['custom'] as Map<String, dynamic> ?? const {},
      classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      lockState: LockState.values.firstWhere(
        (e) => e.toString() == (json['lockState'] as String),
        orElse: () => LockState.available,
      ),
    );
  }
}

/// A flow stencil object on the diagram
class FlowStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  final String? sourceNodeId;
  final String? targetNodeId;
  final bool authRequired;
  double x;
  double y;

  FlowStencil({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.sourceNodeId,
    this.targetNodeId,
    this.authRequired = false,
    this.name,
    this.description,
    this.custom,
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString(),
        'sourceNodeId': sourceNodeId,
        'targetNodeId': targetNodeId,
        'authRequired': authRequired,
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': custom,
        'classification': classification.toMap(),
        'lockState': lockState.toString(),
      };

  factory FlowStencil.dataFlow({
    required String id,
    String name = 'Data Flow',
    String? sourceNodeId,
    String? targetNodeId,
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return FlowStencil(
      id: id,
      type: StencilType.dataFlow,
      name: name,
      description: description,
      sourceNodeId: sourceNodeId,
      targetNodeId: targetNodeId,
      x: x,
      y: y,
    );
  }

  factory FlowStencil.controlFlow({
    required String id,
    String name = 'Control Flow',
    String? sourceNodeId,
    String? targetNodeId,
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return FlowStencil(
      id: id,
      type: StencilType.controlFlow,
      name: name,
      description: description,
      sourceNodeId: sourceNodeId,
      targetNodeId: targetNodeId,
      x: x,
      y: y,
    );
  }

  factory FlowStencil.fromJson(Map<String, dynamic> json) {
    return FlowStencil(
      id: json['id'] as String,
      type: StencilType.values.firstWhere(
        (e) => e.toString() == (json['type'] as String),
        orElse: () => StencilType.dataFlow,
      ),
      sourceNodeId: json['sourceNodeId'] as String?,
      targetNodeId: json['targetNodeId'] as String?,
      authRequired: json['authRequired'] as bool? ?? false,
      x: (json['x'] as num).double,
      y: (json['y'] as num).double,
      name: json['name'] as String?,
      description: json['description'] as String?,
      custom: json['custom'] as Map<String, dynamic> ?? const {},
      classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      lockState: LockState.values.firstWhere(
        (e) => e.toString() == (json['lockState'] as String),
        orElse: () => LockState.available,
      ),
    );
  }
}

/// A boundary stencil object on the diagram
class BoundaryStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  double x;
  double y;

  BoundaryStencil({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.name,
    this.description,
    this.custom,
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString(),
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': custom,
        'classification': classification.toMap(),
        'lockState': lockState.toString(),
      };

  factory BoundaryStencil.perimeter({
    required String id,
    String name = 'Perimeter',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return BoundaryStencil(
      id: id,
      type: StencilType.boundary,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory BoundaryStencil.crossBoundary({
    required String id,
    String name = 'Cross-Boundary',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return BoundaryStencil(
      id: id,
      type: StencilType.crossBoundary,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory BoundaryStencil.external({
    required String id,
    String name = 'External',
    String? description,
    double x = 0.0,
    double y = 0.0,
  }) {
    return BoundaryStencil(
      id: id,
      type: StencilType.external,
      name: name,
      description: description,
      x: x,
      y: y,
    );
  }

  factory BoundaryStencil.fromJson(Map<String, dynamic> json) {
    return BoundaryStencil(
      id: json['id'] as String,
      type: StencilType.values.firstWhere(
        (e) => e.toString() == (json['type'] as String),
        orElse: () => StencilType.boundary,
      ),
      x: (json['x'] as num).double,
      y: (json['y'] as num).double,
      name: json['name'] as String?,
      description: json['description'] as String?,
      custom: json['custom'] as Map<String, dynamic> ?? const {},
      classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      lockState: LockState.values.firstWhere(
        (e) => e.toString() == (json['lockState'] as String),
        orElse: () => LockState.available,
      ),
    );
  }
}

/// A container stencil object on the diagram
class ContainerStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  double x;
  double y;

  ContainerStencil({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.name,
    this.description,
    this.custom,
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString(),
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': custom,
        'classification': classification.toMap(),
        'lockState': lockState.toString(),
      };

  factory ContainerStencil.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String;
    final type = StencilType.values.firstWhere(
      (e) => e.toString() == typeStr,
      orElse: () => StencilType.server,
    );
    return ContainerStencil(
      id: json['id'] as String,
      type: type,
      x: (json['x'] as num).double,
      y: (json['y'] as num).double,
      name: json['name'] as String,
      description: json['description'] as String?,
      custom: json['custom'] as Map<String, dynamic> ?? const {},
      classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      lockState: LockState.values.firstWhere(
        (e) => e.toString() == (json['lockState'] as String),
        orElse: () => LockState.available,
      ),
    );
  }
}

/// A diagram stencil object on the diagram grid
class Diagram extends StencilAttributes {
  final String id;
  final String name;
  final String? description;
  List<NodeStencil> nodes;
  List<FlowStencil> flows;
  List<BoundaryStencil> boundaries;
  List<ContainerStencil> containerStencils;
  Map<String, String> policies; // policyId -> policy content
  double x;
  double y;
  double z;

  Diagram({
    required this.id,
    required this.name,
    this.description,
    this.nodes = const [],
    this.flows = const [],
    this.boundaries = const [],
    this.containerStencils = const [],
    this.policies = const {},
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    this.classification = const DataClassification(0),
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'flows': flows.map((f) => f.toJson()).toList(),
        'boundaries': boundaries.map((b) => b.toJson()).toList(),
        'container_stencils': containerStencils.map((c) => c.toJson()).toList(),
        'policies': policies,
        'x': x,
        'y': y,
        'z': z,
        'classification': classification.toMap(),
      };

  factory Diagram.fromJson(Map<String, dynamic> json) => Diagram(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        nodes: (json['nodes'] as List).map((n) => NodeStencil.fromJson(n as Map<String, dynamic>)).toList(),
        flows: (json['flows'] as List).map((f) => FlowStencil.fromJson(f as Map<String, dynamic>)).toList(),
        boundaries: (json['boundaries'] as List).map((b) => BoundaryStencil.fromJson(b as Map<String, dynamic>)).toList(),
        containerStencils: (json['container_stencils'] as List).map((c) => ContainerStencil.fromJson(c as Map<String, dynamic>)).toList(),
        policies: json['policies'] as Map<String, String> ?? const {},
        x: (json['x'] as num).double,
        y: (json['y'] as num).double,
        z: (json['z'] as num).double,
        classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      );
}

/// The main model for the Sozu ecosystem.
class SozuModel extends ChangeNotifier {
  final int dbId;
  final String humanId;
  final String name;
  String? description;
  List<Diagram> diagrams;
  Map<String, String> policies; // policyId -> policy content
  double x;
  double y;
  double z;
  DataClassification classification;

  String? selectedDiagramId;
  bool isConnectionMode = false;
  bool autoSaveEnabled = false;
  Duration autoSaveInterval = const Duration(seconds: 30);
  Timer? _autoSaveTimer;

  SozuModel({
    required this.dbId,
    required this.humanId,
    required this.name,
    this.description,
    this.diagrams = const [],
    this.policies = const {},
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    this.classification = const DataClassification(0),
  }) : super();

  bool get isDirty => _isDirty;

  void markDirty() {
    _isDirty = true;
    notifyListeners();
  }

  void selectDiagram(int id) {
    selectedDiagramId = id.toString();
    notifyListeners();
  }

  Diagram? diagramById(int id) {
    return diagrams.firstWhere(
      (d) => d.id == id,
      orElse: () => const Diagram(id: 0, name: ''),
    );
  }

  void addDiagram(Diagram diagram) {
    diagrams.add(diagram);
    notifyListeners();
  }

  void addNode(int diagramId, NodeStencil node) {
    final diagram = diagrams.firstWhere((d) => d.id == diagramId);
    diagram.nodes.add(node);
    notifyListeners();
  }

  void addFlow(int diagramId, FlowStencil flow) {
    final diagram = diagrams.firstWhere((d) => d.id == diagramId);
    diagram.flows.add(flow);
    notifyListeners();
  }

  void addBoundary(int diagramId, BoundaryStencil boundary) {
    final diagram = diagrams.firstWhere((d) => d.id == diagramId);
    diagram.boundaries.add(boundary);
    notifyListeners();
  }

  /// Persists the current state of the model to the database.
  Future<void> save() async {
    final newDbId = await PersistenceManager().saveModel(this);
    dbId = newDbId;
    _isDirty = false;
    notifyListeners();
  }

  /// Loads the model from the database using its human-readable ID.
  /// This will overwrite the current diagrams in the model.
  Future<void> load(String humanId) async {
    final loaded = await PersistenceManager().loadModel(humanId);
    if (loaded != null) {
      this.diagrams = loaded.diagrams;
      this.classification = loaded.classification;
      notifyListeners();
    }
  }

  /// Fetches all saved models from the database.
  Future<List<SozuModel>> fetchAllModels() async {
    return PersistenceManager().getAllModels();
  }

  Map<String, dynamic> toJson() => {
        'db_id': dbId,
        'human_id': humanId,
        'name': name,
        'description': description,
        'diagrams': diagrams.map((d) => d.toJson()).toList(),
        'policies': policies,
        'classification': classification.toMap(),
      };

  factory SozuModel.fromJson(Map<String, dynamic> json) => SozuModel(
        dbId: json['db_id'] as int,
        humanId: json['human_id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        diagrams: (json['diagrams'] as List).map((d) => Diagram.fromJson(d as Map<String, dynamic>)).toList(),
        policies: json['policies'] as Map<String, String> ?? const {},
        classification: DataClassification.fromMap(json['classification'] as Map<String, dynamic>),
      );

  void startAutoSave() {
    if (autoSaveEnabled && _autoSaveTimer == null) {
      _autoSaveTimer = Timer.periodic(autoSaveInterval, (timer) {
        save();
      });
    }
  }

  void stopAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
  }

  @override
  void dispose() {
    stopAutoSave();
    super.dispose();
  }
}

/// Global instance of the Sozu Model
final sharedModel = SozuModel(
  dbId: 0,
  humanId: 'default',
  name: 'My Security Model',
  diagrams: [
    Diagram(
      id: 'diagram-1',
      name: 'Main Diagram',
      x: 0,
      y: 0,
      z: 0,
    ),
    Diagram(
      id: 'diagram-2',
      name: 'Data Persistence',
      x: 300,
      y: 200,
      z: -100,
    ),
    Diagram(
      id: 'diagram-3',
      name: 'Compute Layer',
      x: -300,
      y: 200,
      z: -100,
    ),
  ],
);
