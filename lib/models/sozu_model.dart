import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/models/lock_state.dart';
import 'package:sozu_tmt/persistence/persistence_manager.dart';

/// Sozu domain model types used by the app.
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
  // ignore: constant_identifier_names
  external_service,
}

StencilType _parseStencilType(dynamic raw, StencilType fallback) {
  if (raw is! String || raw.isEmpty) return fallback;
  final normalized = raw.startsWith('StencilType.')
      ? raw.substring('StencilType.'.length)
      : raw;
  for (final value in StencilType.values) {
    if (value.name == normalized) return value;
  }
  return fallback;
}

LockState _parseLockState(dynamic raw) {
  if (raw is! String || raw.isEmpty) return LockState.available;
  final normalized =
      raw.startsWith('LockState.') ? raw.substring('LockState.'.length) : raw;
  for (final value in LockState.values) {
    if (value.name == normalized) return value;
  }
  return LockState.available;
}

Map<String, dynamic> _parseMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  if (raw is String && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // Ignore malformed JSON strings in custom fields.
    }
  }
  return <String, dynamic>{};
}

List<String> _parseStringList(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }
  if (raw is String && raw.isNotEmpty) {
    return raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return <String>[];
}

Map<String, String> _parsePolicies(dynamic raw) {
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
  }
  return <String, String>{};
}

double _parseDouble(dynamic raw, [double fallback = 0.0]) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw) ?? fallback;
  return fallback;
}

Map<String, String> _toCoreCustomMap(Map<String, dynamic> raw) {
  return raw.map((k, v) => MapEntry(k, v?.toString() ?? ''));
}

dynamic _toCoreNodeType(StencilType type) {
  switch (type) {
    case StencilType.server:
      return 'server';
    case StencilType.client:
      return 'client';
    case StencilType.database:
      return 'database';
    case StencilType.application:
      return 'application';
    case StencilType.service:
      return 'service';
    case StencilType.firewall:
      return 'firewall';
    case StencilType.external_service:
      return 'external_service';
    default:
      return {'other': type.name};
  }
}

String _toCoreFlowType(StencilType type) {
  return type == StencilType.controlFlow ? 'control' : 'data';
}

String _toCoreBoundaryType(StencilType type) {
  switch (type) {
    case StencilType.crossBoundary:
      return 'cross_boundary';
    case StencilType.external:
      return 'external';
    case StencilType.boundary:
    case StencilType.perimeter:
    default:
      return 'perimeter';
  }
}

/// Qualitative flow category tag matching `sozu_core::core::flow::FlowCategory`.
class FlowCategory {
  final int value;
  final String label;

  const FlowCategory({
    required this.value,
    required this.label,
  });

  factory FlowCategory.fromJson(Map<String, dynamic> json) {
    final rawVal = json['value'];
    final intVal = rawVal is num ? rawVal.toInt() : int.tryParse('$rawVal') ?? 0;
    return FlowCategory(
      value: intVal,
      label: (json['label'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'value': value,
        'label': label,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlowCategory && value == other.value && label == other.label;

  @override
  int get hashCode => Object.hash(value, label);
}

List<FlowCategory> _parseFlowCategories(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((m) => FlowCategory.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }
  return <FlowCategory>[];
}

/// Attributes for a stencil object on the diagram.
abstract class StencilAttributes {
  final String name;
  final String description;
  final Map<String, dynamic> custom;
  final DataClassification classification;
  final LockState lockState;

  StencilAttributes({
    required this.name,
    this.description = '',
    Map<String, dynamic>? custom,
    this.classification = const DataClassification(0),
    this.lockState = LockState.available,
  }) : custom = custom != null
            ? Map<String, dynamic>.from(custom)
            : <String, dynamic>{};

  Map<String, dynamic> toJson();
}

/// A node stencil object on the diagram.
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
    List<String>? authorizedUsers,
    Map<String, dynamic>? meta,
    super.name = '',
    super.description = '',
    this.x = 0.0,
    this.y = 0.0,
    super.custom,
    super.classification = const DataClassification(0),
    super.lockState = LockState.available,
  })  : authorizedUsers = authorizedUsers != null
            ? List<String>.from(authorizedUsers)
            : <String>[],
        meta = meta != null
            ? Map<String, dynamic>.from(meta)
            : <String, dynamic>{};

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'authorizedUsers': List<String>.from(authorizedUsers),
        'meta': Map<String, dynamic>.from(meta),
        'name': name,
        'description': description,
        'x': x,
        'y': y,
        'custom': Map<String, dynamic>.from(custom),
        'classification': classification.toMap(),
        'lockState': lockState.name,
      };

  /// Serializes into canonical `sozu-core` `Node` JSON (excluding UI coordinates/lock state).
  Map<String, dynamic> toCoreJson() => {
        'id': id,
        'name': name,
        'node_type': _toCoreNodeType(type),
        'attributes': {
          'classification': classification.value,
          'authorized_users': List<String>.from(authorizedUsers),
          'description': description,
          'custom': _toCoreCustomMap(custom),
        },
      };

  factory NodeStencil.server({
    required String id,
    String name = 'Server',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.server,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.client({
    required String id,
    String name = 'Client',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.client,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.database({
    required String id,
    String name = 'Database',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.database,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.application({
    required String id,
    String name = 'Application',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.application,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.service({
    required String id,
    String name = 'Service',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.service,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.firewall({
    required String id,
    String name = 'Firewall',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      NodeStencil(
        id: id,
        type: StencilType.firewall,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory NodeStencil.fromJson(Map<String, dynamic> json) {
    final classificationRaw = json['classification'] ??
        json['dataClassification'] ??
        json['data_classification'];
    return NodeStencil(
      id: (json['human_id'] ?? json['id'] ?? '').toString(),
      type: _parseStencilType(json['type'], StencilType.server),
      authorizedUsers: _parseStringList(
          json['authorizedUsers'] ?? json['authorized_users']),
      meta: _parseMap(json['meta']),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      custom: _parseMap(json['custom']),
      classification: DataClassification.fromMap(classificationRaw),
      lockState: _parseLockState(json['lockState'] ?? json['lock_state']),
    );
  }
}

/// A flow stencil object on the diagram.
class FlowStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  final String? sourceNodeId;
  final String? targetNodeId;
  final bool authRequired;
  final List<FlowCategory> categories;
  double x;
  double y;

  FlowStencil({
    required this.id,
    required this.type,
    this.x = 0.0,
    this.y = 0.0,
    this.sourceNodeId,
    this.targetNodeId,
    this.authRequired = false,
    List<FlowCategory>? categories,
    super.name = '',
    super.description = '',
    super.custom,
    super.classification = const DataClassification(0),
    super.lockState = LockState.available,
  }) : categories = categories != null
            ? List<FlowCategory>.from(categories)
            : <FlowCategory>[];

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'sourceNodeId': sourceNodeId,
        'targetNodeId': targetNodeId,
        'authRequired': authRequired,
        'categories': categories.map((c) => c.toJson()).toList(),
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': Map<String, dynamic>.from(custom),
        'classification': classification.toMap(),
        'lockState': lockState.name,
      };

  /// Serializes into canonical `sozu-core` `Flow` JSON.
  Map<String, dynamic> toCoreJson() => {
        'id': id,
        'name': name,
        'flow_type': _toCoreFlowType(type),
        'source': sourceNodeId ?? '',
        'target': targetNodeId ?? '',
        'attributes': {
          'direction': 'inbound',
          'auth_required': authRequired,
          'authorized_users': <String>[],
          'classification': classification.value,
          'categories': categories.map((c) => c.toJson()).toList(),
          'description': description,
          'custom': _toCoreCustomMap(custom),
        },
      };

  factory FlowStencil.dataFlow({
    required String id,
    String name = 'Data Flow',
    String? sourceNodeId,
    String? targetNodeId,
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      FlowStencil(
        id: id,
        type: StencilType.dataFlow,
        name: name,
        description: description,
        sourceNodeId: sourceNodeId,
        targetNodeId: targetNodeId,
        x: x,
        y: y,
      );

  factory FlowStencil.controlFlow({
    required String id,
    String name = 'Control Flow',
    String? sourceNodeId,
    String? targetNodeId,
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      FlowStencil(
        id: id,
        type: StencilType.controlFlow,
        name: name,
        description: description,
        sourceNodeId: sourceNodeId,
        targetNodeId: targetNodeId,
        x: x,
        y: y,
      );

  factory FlowStencil.fromJson(Map<String, dynamic> json) {
    final authRaw = json['authRequired'] ?? json['auth_required'];
    final authRequired = authRaw is bool ? authRaw : (authRaw == 1);
    return FlowStencil(
      id: (json['human_id'] ?? json['id'] ?? '').toString(),
      type: _parseStencilType(json['type'], StencilType.dataFlow),
      sourceNodeId:
          (json['sourceNodeId'] ?? json['source_node_id']) as String?,
      targetNodeId:
          (json['targetNodeId'] ?? json['target_node_id']) as String?,
      authRequired: authRequired,
      categories: _parseFlowCategories(json['categories']),
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      custom: _parseMap(json['custom']),
      classification: DataClassification.fromMap(
          json['classification'] ?? json['dataClassification']),
      lockState: _parseLockState(json['lockState'] ?? json['lock_state']),
    );
  }
}

/// A boundary stencil object on the diagram.
class BoundaryStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  double x;
  double y;

  BoundaryStencil({
    required this.id,
    required this.type,
    this.x = 0.0,
    this.y = 0.0,
    super.name = '',
    super.description = '',
    super.custom,
    super.classification = const DataClassification(0),
    super.lockState = LockState.available,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': Map<String, dynamic>.from(custom),
        'classification': classification.toMap(),
        'lockState': lockState.name,
      };

  /// Serializes into canonical `sozu-core` `Boundary` JSON.
  Map<String, dynamic> toCoreJson() => {
        'id': id,
        'name': name,
        'boundary_type': _toCoreBoundaryType(type),
        'attributes': {
          'classification': classification.value,
          'description': description,
          'custom': _toCoreCustomMap(custom),
        },
      };

  factory BoundaryStencil.perimeter({
    required String id,
    String name = 'Perimeter',
    String description = '',
    double x = 0.0,
    double y = 0.0,
    Map<String, dynamic>? custom,
  }) =>
      BoundaryStencil(
        id: id,
        type: StencilType.boundary,
        name: name,
        description: description,
        x: x,
        y: y,
        custom: custom,
      );

  factory BoundaryStencil.crossBoundary({
    required String id,
    String name = 'Cross-Boundary',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      BoundaryStencil(
        id: id,
        type: StencilType.crossBoundary,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory BoundaryStencil.external({
    required String id,
    String name = 'External',
    String description = '',
    double x = 0.0,
    double y = 0.0,
  }) =>
      BoundaryStencil(
        id: id,
        type: StencilType.external,
        name: name,
        description: description,
        x: x,
        y: y,
      );

  factory BoundaryStencil.fromJson(Map<String, dynamic> json) {
    return BoundaryStencil(
      id: (json['human_id'] ?? json['id'] ?? '').toString(),
      type: _parseStencilType(
          json['type'] ?? json['boundary_type'], StencilType.boundary),
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      custom: _parseMap(json['custom']),
      classification: DataClassification.fromMap(
          json['classification'] ?? json['dataClassification']),
      lockState: _parseLockState(json['lockState'] ?? json['lock_state']),
    );
  }
}

/// A container stencil object on the diagram.
class ContainerStencil extends StencilAttributes {
  final String id;
  final StencilType type;
  final String? targetDiagramId;
  double x;
  double y;

  ContainerStencil({
    required this.id,
    required this.type,
    this.targetDiagramId,
    this.x = 0.0,
    this.y = 0.0,
    super.name = '',
    super.description = '',
    super.custom,
    super.classification = const DataClassification(0),
    super.lockState = LockState.available,
  });

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'targetDiagramId': targetDiagramId,
        'x': x,
        'y': y,
        'name': name,
        'description': description,
        'custom': Map<String, dynamic>.from(custom),
        'classification': classification.toMap(),
        'lockState': lockState.name,
      };

  /// Serializes into canonical `sozu-core` `ContainerStencil` JSON.
  Map<String, dynamic> toCoreJson() => {
        'id': id,
        'name': name,
        'description': description,
        'target_diagram_id': targetDiagramId ?? '',
        'classification': classification.value,
        'custom': _toCoreCustomMap(custom),
      };

  factory ContainerStencil.fromJson(Map<String, dynamic> json) {
    return ContainerStencil(
      id: (json['human_id'] ?? json['id'] ?? '').toString(),
      type: _parseStencilType(json['type'], StencilType.server),
      targetDiagramId:
          (json['targetDiagramId'] ?? json['target_diagram_id']) as String?,
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      custom: _parseMap(json['custom']),
      classification: DataClassification.fromMap(
          json['classification'] ?? json['dataClassification']),
      lockState: _parseLockState(json['lockState'] ?? json['lock_state']),
    );
  }
}

/// A diagram stencil object on the diagram grid.
class Diagram extends StencilAttributes {
  final String id;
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
    required super.name,
    super.description = '',
    List<NodeStencil>? nodes,
    List<FlowStencil>? flows,
    List<BoundaryStencil>? boundaries,
    List<ContainerStencil>? containerStencils,
    Map<String, String>? policies,
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    super.custom,
    super.classification = const DataClassification(0),
    super.lockState = LockState.available,
  })  : nodes = nodes != null ? List<NodeStencil>.from(nodes) : <NodeStencil>[],
        flows = flows != null ? List<FlowStencil>.from(flows) : <FlowStencil>[],
        boundaries = boundaries != null
            ? List<BoundaryStencil>.from(boundaries)
            : <BoundaryStencil>[],
        containerStencils = containerStencils != null
            ? List<ContainerStencil>.from(containerStencils)
            : <ContainerStencil>[],
        policies = policies != null
            ? Map<String, String>.from(policies)
            : <String, String>{};

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'flows': flows.map((f) => f.toJson()).toList(),
        'boundaries': boundaries.map((b) => b.toJson()).toList(),
        'containerStencils': containerStencils.map((c) => c.toJson()).toList(),
        'policies': Map<String, String>.from(policies),
        'x': x,
        'y': y,
        'z': z,
        'classification': classification.toMap(),
      };

  /// Serializes into canonical `sozu-core` `Diagram` JSON.
  Map<String, dynamic> toCoreJson() => {
        'id': id,
        'name': name,
        'description': description,
        'classification': classification.value,
        'nodes': nodes.map((n) => n.toCoreJson()).toList(),
        'flows': flows.map((f) => f.toCoreJson()).toList(),
        'boundaries': boundaries.map((b) => b.toCoreJson()).toList(),
        'container_stencils':
            containerStencils.map((c) => c.toCoreJson()).toList(),
        'policies': Map<String, String>.from(policies),
        'governance': <Map<String, dynamic>>[],
        'custom': _toCoreCustomMap(custom),
      };

  factory Diagram.fromJson(Map<String, dynamic> json) {
    final rawContainers =
        json['containerStencils'] ?? json['container_stencils'];
    return Diagram(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      nodes: (json['nodes'] as List? ?? const [])
          .map((n) => NodeStencil.fromJson(Map<String, dynamic>.from(n as Map)))
          .toList(),
      flows: (json['flows'] as List? ?? const [])
          .map((f) => FlowStencil.fromJson(Map<String, dynamic>.from(f as Map)))
          .toList(),
      boundaries: (json['boundaries'] as List? ?? const [])
          .map((b) =>
              BoundaryStencil.fromJson(Map<String, dynamic>.from(b as Map)))
          .toList(),
      containerStencils: (rawContainers as List? ?? const [])
          .map((c) =>
              ContainerStencil.fromJson(Map<String, dynamic>.from(c as Map)))
          .toList(),
      policies: _parsePolicies(json['policies']),
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      z: _parseDouble(json['z']),
      classification: DataClassification.fromMap(json['classification']),
    );
  }
}

/// The main model for the Sozu ecosystem.
class SozuModel extends ChangeNotifier {
  int dbId;
  String humanId;
  String name;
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
  bool _isDirty = false;

  SozuModel({
    this.dbId = 0,
    required this.humanId,
    required this.name,
    this.description,
    List<Diagram>? diagrams,
    Map<String, String>? policies,
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    this.classification = const DataClassification(0),
  })  : diagrams =
            diagrams != null ? List<Diagram>.from(diagrams) : <Diagram>[],
        policies = policies != null
            ? Map<String, String>.from(policies)
            : <String, String>{};

  bool get isDirty => _isDirty;

  void markDirty() {
    _isDirty = true;
    notifyListeners();
  }

  void selectDiagram(String id) {
    selectedDiagramId = id;
    notifyListeners();
  }

  Diagram? diagramById(String id) {
    for (final d in diagrams) {
      if (d.id == id) return d;
    }
    return null;
  }

  void addDiagram(Diagram diagram) {
    diagrams.add(diagram);
    _isDirty = true;
    notifyListeners();
  }

  void addNode(String diagramId, NodeStencil node) {
    final diagram = diagramById(diagramId);
    if (diagram == null) return;
    diagram.nodes.add(node);
    _isDirty = true;
    notifyListeners();
  }

  void addFlow(String diagramId, FlowStencil flow) {
    final diagram = diagramById(diagramId);
    if (diagram == null) return;
    diagram.flows.add(flow);
    _isDirty = true;
    notifyListeners();
  }

  void addBoundary(String diagramId, BoundaryStencil boundary) {
    final diagram = diagramById(diagramId);
    if (diagram == null) return;
    diagram.boundaries.add(boundary);
    _isDirty = true;
    notifyListeners();
  }

  /// Creates an independent deep copy of this model (useful when instantiating templates).
  SozuModel deepCopy() => SozuModel.fromJson(toJson());

  /// Persists the current state of the model to storage.
  Future<void> save() async {
    final newDbId = await PersistenceManager().saveModel(this);
    if (newDbId != null) {
      dbId = newDbId;
    }
    _isDirty = false;
    notifyListeners();
  }

  /// Loads the model from storage using its human-readable ID.
  Future<void> load(String id) async {
    final loaded = await PersistenceManager().loadModel(id);
    if (loaded != null) {
      dbId = loaded.dbId;
      humanId = loaded.humanId;
      name = loaded.name;
      description = loaded.description;
      diagrams = loaded.diagrams;
      policies = loaded.policies;
      classification = loaded.classification;
      _isDirty = false;
      notifyListeners();
    }
  }

  /// Fetches all saved models from storage.
  Future<List<SozuModel>> fetchAllModels() async {
    return PersistenceManager().getAllModels();
  }

  Map<String, dynamic> toJson() => {
        'dbId': dbId,
        'humanId': humanId,
        'name': name,
        'description': description,
        'diagrams': diagrams.map((d) => d.toJson()).toList(),
        'policies': Map<String, String>.from(policies),
        'x': x,
        'y': y,
        'z': z,
        'classification': classification.toMap(),
      };

  /// Serializes into canonical `sozu-core` `Model` JSON.
  Map<String, dynamic> toCoreJson() => {
        'id': humanId,
        'name': name,
        'description': description ?? '',
        'classification': classification.value,
        'diagrams': {
          for (final d in diagrams) d.id: d.toCoreJson(),
        },
        'entry_points': <String, String>{},
        'policies': Map<String, String>.from(policies),
      };

  factory SozuModel.fromJson(Map<String, dynamic> json) {
    final dbIdRaw = json['dbId'] ?? json['db_id'] ?? 0;
    final humanIdRaw = json['humanId'] ?? json['human_id'] ?? '';
    return SozuModel(
      dbId: dbIdRaw is num ? dbIdRaw.toInt() : 0,
      humanId: humanIdRaw.toString(),
      name: (json['name'] as String?) ?? '',
      description: json['description'] as String?,
      diagrams: (json['diagrams'] as List? ?? const [])
          .map((d) => Diagram.fromJson(Map<String, dynamic>.from(d as Map)))
          .toList(),
      policies: _parsePolicies(json['policies']),
      x: _parseDouble(json['x']),
      y: _parseDouble(json['y']),
      z: _parseDouble(json['z']),
      classification: DataClassification.fromMap(json['classification']),
    );
  }

  void startAutoSave() {
    if (autoSaveEnabled && _autoSaveTimer == null) {
      _autoSaveTimer = Timer.periodic(autoSaveInterval, (_) {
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

/// Global instance of the Sozu Model.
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
