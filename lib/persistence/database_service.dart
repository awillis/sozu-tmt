import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/farm_hash.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';

/// SQLite implementation of [PersistenceProvider] for desktop platforms.
class SQLiteProvider implements PersistenceProvider {
  static final SQLiteProvider _instance = SQLiteProvider._internal();
  factory SQLiteProvider() => _instance;
  SQLiteProvider._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final appDir = await getApplicationDocumentsDirectory();
    final dbDir = Directory(appDir.path);
    if (!dbDir.existsSync()) {
      dbDir.createSync(recursive: true);
    }
    final dbPath = join(dbDir.path, 'sozu.db');

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS models (
        id INTEGER PRIMARY KEY,
        human_id TEXT UNIQUE,
        name TEXT,
        description TEXT,
        classification INTEGER DEFAULT 0
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS diagrams (
        id INTEGER PRIMARY KEY,
        model_id INTEGER,
        human_id TEXT UNIQUE,
        name TEXT,
        description TEXT,
        x REAL DEFAULT 0,
        y REAL DEFAULT 0,
        z REAL DEFAULT 0,
        FOREIGN KEY(model_id) REFERENCES models(id) ON DELETE CASCADE
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS nodes (
        id INTEGER PRIMARY KEY,
        human_id TEXT UNIQUE,
        diagram_id INTEGER,
        type TEXT,
        name TEXT,
        description TEXT,
        classification INTEGER DEFAULT 0,
        authorized_users TEXT,
        x REAL,
        y REAL,
        custom TEXT,
        FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
      );
    ''');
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
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS boundaries (
        id INTEGER PRIMARY KEY,
        human_id TEXT UNIQUE,
        diagram_id INTEGER,
        type TEXT,
        name TEXT,
        description TEXT,
        x REAL,
        y REAL,
        custom TEXT,
        FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS container_stencils (
        id INTEGER PRIMARY KEY,
        human_id TEXT UNIQUE,
        diagram_id INTEGER,
        type TEXT,
        name TEXT,
        description TEXT,
        target_diagram_id TEXT,
        x REAL,
        y REAL,
        custom TEXT,
        FOREIGN KEY(diagram_id) REFERENCES diagrams(id) ON DELETE CASCADE
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT
      );
    ''');
  }

  @override
  Future<int> saveModel(SozuModel model) async {
    final db = await database;
    final id = FarmHash.hash64(model.humanId);
    await db.insert(
      'models',
      {
        'id': id,
        'human_id': model.humanId,
        'name': model.name,
        'description': model.description,
        'classification': model.classification.value,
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
      where: 'human_id = ?',
      whereArgs: [humanId],
    );

    if (result.isEmpty) return null;

    final row = result.first;
    final modelId = row['id'] as int;
    final diagrams = await loadDiagrams(modelId);

    return SozuModel(
      dbId: modelId,
      humanId: (row['human_id'] as String?) ?? humanId,
      name: (row['name'] as String?) ?? '',
      description: row['description'] as String?,
      classification: DataClassification((row['classification'] as int?) ?? 0),
      diagrams: diagrams,
    );
  }

  @override
  Future<List<SozuModel>> getAllModels() async {
    final db = await database;
    final rows = await db.query('models');
    return rows.map((m) {
      return SozuModel(
        dbId: (m['id'] as int?) ?? 0,
        humanId: (m['human_id'] as String?) ?? '',
        name: (m['name'] as String?) ?? '',
        description: m['description'] as String?,
        classification: DataClassification((m['classification'] as int?) ?? 0),
      );
    }).toList();
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> settings) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': 'app_settings', 'value': jsonEncode(settings)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<Map<String, dynamic>?> loadSettings() async {
    final db = await database;
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: ['app_settings'],
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['value'] as String?;
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> deleteModel(String humanId) async {
    final db = await database;
    await db.delete('models', where: 'human_id = ?', whereArgs: [humanId]);
  }

  @override
  Future<void> dispose() async {
    await _database?.close();
    _database = null;
  }

  Future<List<Diagram>> loadDiagrams(int modelId) async {
    final db = await database;
    final query = await db.query(
      'diagrams',
      where: 'model_id = ?',
      whereArgs: [modelId],
    );

    final diagrams = <Diagram>[];
    for (final row in query) {
      final diagramId = row['id'] as int;
      final humanId = (row['human_id'] as String?) ?? diagramId.toString();
      final nodes = await loadNodes(diagramId);
      final flows = await loadFlows(diagramId);
      final boundaries = await loadBoundaries(diagramId);
      final containerStencils = await loadContainerStencils(diagramId);

      diagrams.add(Diagram(
        id: humanId,
        name: (row['name'] as String?) ?? '',
        description: (row['description'] as String?) ?? '',
        nodes: nodes,
        flows: flows,
        boundaries: boundaries,
        containerStencils: containerStencils,
        x: (row['x'] as num?)?.toDouble() ?? 0.0,
        y: (row['y'] as num?)?.toDouble() ?? 0.0,
        z: (row['z'] as num?)?.toDouble() ?? 0.0,
      ));
    }
    return diagrams;
  }

  Future<List<NodeStencil>> loadNodes(int diagramId) async {
    final db = await database;
    final rows = await db.query(
      'nodes',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return rows.map((row) => NodeStencil.fromJson(row)).toList();
  }

  Future<List<FlowStencil>> loadFlows(int diagramId) async {
    final db = await database;
    final rows = await db.query(
      'flows',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return rows.map((row) => FlowStencil.fromJson(row)).toList();
  }

  Future<List<BoundaryStencil>> loadBoundaries(int diagramId) async {
    final db = await database;
    final rows = await db.query(
      'boundaries',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return rows.map((row) => BoundaryStencil.fromJson(row)).toList();
  }

  Future<List<ContainerStencil>> loadContainerStencils(int diagramId) async {
    final db = await database;
    final rows = await db.query(
      'container_stencils',
      where: 'diagram_id = ?',
      whereArgs: [diagramId],
    );
    return rows.map((row) => ContainerStencil.fromJson(row)).toList();
  }

  @override
  Future<int> saveDiagram(String modelId, Diagram diagram) async {
    final db = await database;
    final id = FarmHash.hash64(diagram.id);
    final parsedModelId = int.tryParse(modelId) ?? FarmHash.hash64(modelId);
    await db.insert(
      'diagrams',
      {
        'id': id,
        'model_id': parsedModelId,
        'human_id': diagram.id,
        'name': diagram.name,
        'description': diagram.description,
        'x': diagram.x,
        'y': diagram.y,
        'z': diagram.z,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  @override
  Future<void> saveNodes(String diagramId, List<NodeStencil> nodes) async {
    final db = await database;
    final diagId = int.tryParse(diagramId) ?? FarmHash.hash64(diagramId);
    for (final node in nodes) {
      await db.insert(
        'nodes',
        {
          'id': FarmHash.hash64(node.id),
          'human_id': node.id,
          'diagram_id': diagId,
          'type': node.type.name,
          'name': node.name,
          'description': node.description,
          'classification': node.classification.value,
          'authorized_users': node.authorizedUsers.join(','),
          'x': node.x,
          'y': node.y,
          'custom': jsonEncode(node.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  @override
  Future<void> saveFlows(String diagramId, List<FlowStencil> flows) async {
    final db = await database;
    final diagId = int.tryParse(diagramId) ?? FarmHash.hash64(diagramId);
    for (final flow in flows) {
      await db.insert(
        'flows',
        {
          'id': FarmHash.hash64(flow.id),
          'human_id': flow.id,
          'diagram_id': diagId,
          'type': flow.type.name,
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

  @override
  Future<void> saveBoundaries(
      String diagramId, List<BoundaryStencil> boundaries) async {
    final db = await database;
    final diagId = int.tryParse(diagramId) ?? FarmHash.hash64(diagramId);
    for (final b in boundaries) {
      await db.insert(
        'boundaries',
        {
          'id': FarmHash.hash64(b.id),
          'human_id': b.id,
          'diagram_id': diagId,
          'type': b.type.name,
          'name': b.name,
          'description': b.description,
          'x': b.x,
          'y': b.y,
          'custom': jsonEncode(b.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  @override
  Future<void> saveContainerStencils(
      String diagramId, List<ContainerStencil> containerStencils) async {
    final db = await database;
    final diagId = int.tryParse(diagramId) ?? FarmHash.hash64(diagramId);
    for (final c in containerStencils) {
      await db.insert(
        'container_stencils',
        {
          'id': FarmHash.hash64(c.id),
          'human_id': c.id,
          'diagram_id': diagId,
          'type': c.type.name,
          'name': c.name,
          'description': c.description,
          'target_diagram_id': c.targetDiagramId,
          'x': c.x,
          'y': c.y,
          'custom': jsonEncode(c.custom),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }
}
