import 'dart:io';
import 'dart:typed_data';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'package:path/path.dart';
import '../models/sozu_model.dart';
import 'farm_hash.dart';
import 'persistence_provider.dart';

/// SQLite implementation of the PersistenceProvider.
class SQLiteProvider implements PersistenceProvider {
  static final SQLiteProvider _instance = SQLiteProvider();
  factory SQLiteProvider() => _instance;
  SQLiteProvider._internal();

  Database? _database;
  final String dbPath;

  SQLiteProvider._internal() {
    final dbDir = Directory(getApplicationDocumentsDirectory().path);
    if (!dbDir.existsSync()) {
      dbDir.createSync(recursive: true);
    }
    dbPath = join(dbDir.path, 'sozu.db');
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    sqfliteFfiInit();
    var db = await openDatabase(
      dbPath,
      version: 1,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS models (
              id INTEGER PRIMARY KEY,
              human_id TEXT UNIQUE,
              name TEXT,
              description TEXT
            );
          '));
          await db.execute('''
            CREATE TABLE IF NOT EXISTS diagrams (
              id INTEGER PRIMARY KEY,
              model_id INTEGER,
              human_id TEXT UNIQUE,
              name TEXT,
              description TEXT,
              FOREIGN KEY(model_id) REFERENCES models(id) ON DELETE CASCADE
            );
          '));
          await db.execute('''
            CREATE TABLE IF NOT EXISTS nodes (
              id INTEGER PRIMARY KEY,
              human_id TEXT UNIQUE,
              diagram_id INTEGER,
              type TEXT,
              name TEXT,
              description TEXT,
              data_classification TEXT,
              data_provenance TEXT,
              data_sensitivity TEXT,
              authorized_users TEXT,
              x REAL,
              y REAL,
              custom TEXT,
              FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
            );
          '));
          await db.execute('''
            CREATE TABLE IF NOT EXISTS flows (
              id INTEGER PRIMARY KEY,
              human_id TEXT UNIQUE,
              diagram_id INTEGER,
              type TEXT,
              name TEXT,
              description TEXT,
              source_node_id TEXT,
              target_node_id TEXT,
              auth_required INTEGER,
              x REAL,
              y REAL,
              custom TEXT,
              FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
            );
          '));
          await db.execute('''
            CREATE TABLE IF NOT EXISTS boundaries (
              id INTEGER PRIMARY KEY,
              diagram_id INTEGER,
              type TEXT,
              name TEXT,
              description TEXT,
              boundary_type TEXT,
              x REAL,
              y REAL,
              custom TEXT,
              FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
            );
          '));
          await db.execute('''
            CREATE TABLE IF NOT EXISTS container_stencils (
              id INTEGER PRIMARY KEY,
              diagram_id INTEGER,
              name TEXT,
              description TEXT,
              target_diagram_id TEXT,
              custom TEXT,
              FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
            );
          '));
        }
      },
    );
    return db;
  }

  @override
  Future<int> saveModel(SozuModel model) async {
    final db = await database;
    final id = FarmHash.hash64(model.id);
    await db.insert(
      'models',
      {
        'id': id,
        'name': model.name,
        'description': model.description,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  @override
  Future<SozuModel?> loadModel(String humanId) async {
    final db = await database;
    final result = await db.query(
      'models',
      where: 'id = ?',
      whereArgs: [int.parse(humanId)],
    );


    if (result.isEmpty) return null;

    final row = result.first;
    final modelId = row['id'] as int;
    final diagrams = await loadDiagrams(modelId.toString());

    return SozuModel(
      id: humanId,
      name: row['name'] as String,
      description: row['description'] as String?,
      diagrams: diagrams,
    );
  }

  @override
  Future<List<SozuModel>> getAllModels() async {
    final db = await database;
    final query = await db.query('models');
    return query.map((m) => SozuModel(
      id: m['human_id'] as String,
      name: m['name'] as String,
      description: m['description'] as String?,
      diagrams: [],
    )).toList();
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> settings) async {
    // Not implemented in original DatabaseService
  }

  @override
  Future<Map<String, dynamic>?> loadSettings() async {
    // Not implemented in original DatabaseService
    return null;
  }

  @override
  Future<void> deleteModel(String humanId) async {
    final db = await database;
    await db.delete('models', where: 'id = ?', whereArgs: [int.parse(humanId)]);
  }

  @override
  Future<void> dispose() async {
    // Not implemented in original DatabaseService
  }

  // Helpers for PersistenceManager (Internal to this provider for now)
  Future<List<Diagram>> loadDiagrams(String modelId) async {
    final db = await database;
    final query = await db.query(
      'diagrams',
      where: 'model_id = ?',
      whereArgs: [int.parse(modelId)],
    );
    
    List<Diagram> diagrams = [];
    for (var row in query) {
      final diagramId = row['id'] as int;
      final humanId = row['human_id'] as String;
      final nodes = await loadNodes(diagramId);
      final flows = await loadFlows(diagramId);
      final boundaries = await loadBoundaries(diagramId);
      final containerStencils = await loadContainerStencils(diagramId);
      
      diagrams.add(Diagram(
        id: humanId,
        name: row['name'] as String,
        description: row['description'] as String?,
        nodes: nodes,
        flows: flows,
        boundaries: boundaries,
        containerStencils: containerStencils,
        policies: {},
        x: 0.0,
        y: 0.0,
        z: 0.0,
      ));
    }
    return diagrams;
  }

  Future<List<NodeStencil>> loadNodes(int diagramId) async {
    final db = await database;
    final query = await db.query(
      'nodes',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return (query as List).map((row) => NodeStencil.fromJson(row as Map<String, dynamic>)).toList();
  }

  Future<List<FlowStencil>> loadFlows(int diagramId) async {
    final db = await database;
    final query = await db.query(
      'flows',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return (query as List).map((row) => FlowStencil.fromJson(row as Map<String, dynamic>)).toList();
  }

  Future<List<BoundaryStencil>> loadBoundaries(int diagramId) async {
    final db = await database;
    final query = await db.query(
      'boundaries',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return (query as List).map((row) => BoundaryStencil.fromJson(row as Map<String, dynamic>)).toList();
  }

  Future<List<ContainerStencil>> loadContainerStencils(int diagramId) async {
    final db = await database;
    final query = await db.query(
      'container_stencils',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return (query as List).map((row) => ContainerStencil.fromJson(row as Map<String, dynamic>)).toList();
  }

  // Helper for high-level operations in PersistenceManager
  Future<int> saveDiagram(String modelId, Diagram diagram) async {
    final db = await database;
    final id = FarmHash.hash64(diagram.id);
    await db.insert(
      'diagrams',
      {
        'id': id,
        'model_id': int.parse(modelId),
        'name': diagram.name,
        'description': diagram.description,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes) async {
    final db = await database;
    final diagId = int.parse(diagramId);
    for (var node in nodes) {
      await db.insert(
        'nodes',
        {
          'id': FarmHash.hash64(node.id),
          'human_id': node.id,
          'diagram_id': diagId,
          'type': node.type.toString(),
          'name': node.name,
          'description': node.description,
          'data_classification': node.dataClassification,
          'data_provenance': node.dataProvenance,
          'data_sensitivity': node.dataSensitivity,
          'authorized_users': node.authorizedUsers,
          'x': node.x,
          'y': node.y,
          'custom': jsonEncode(node.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> saveFlows(String diagramId, List<FlowStencil> flows) async {
    final db = await database;
    final diagId = int.parse(diagramId);
    for (var flow in flows) {
      await db.insert(
        'flows',
        {
          'id': FarmHash.hash64(flow.id),
          'human_id': flow.id,
          'diagram_id': diagId,
          'type': flow.type.toString(),
          'name': flow.name,
          'description': flow.description,
          'source_node_id': flow.sourceNodeId,
          'target_node_id': flow.targetNodeId,
          'auth_required': flow.authRequired ? 1 : 0,
          'x': flow.x,
          'y': flow.y,
          'custom': jsonEncode(flow.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> saveBoundaries(String diagramId, List<BoundaryStencil> boundaries) async {
    final db = await database;
    final diagId = int.parse(diagramId);
    for (var b in boundaries) {
      await db.insert(
        'boundaries',
        {
          'id': FarmHash.hash64(b.id),
          'diagram_id': diagId,
          'type': b.type.toString(),
          'name': b.name,
          'description': b.description,
          'boundary_type': b.boundaryType,
          'x': b.x,
          'y': b.y,
          'custom': jsonEncode(b.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }
}
