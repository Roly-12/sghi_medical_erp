// mobile/lib/database/database_helper.dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  
  DatabaseHelper._init();
  
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('sghi_offline.db');
    return _database!;
  }
  
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    
    return await openDatabase(path, version: 1, onCreate: _createDB);
  }
  
  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE pending_operations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        operation TEXT NOT NULL,
        data TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        synced INTEGER DEFAULT 0
      )
    ''');
    
    await db.execute('''
      CREATE TABLE patients (
        id TEXT PRIMARY KEY,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        version INTEGER NOT NULL,
        last_sync INTEGER NOT NULL
      )
    ''');
  }
  
  Future<int> insertPendingOperation(Map<String, dynamic> operation, {required String entityType}) async {
    final db = await database;
    return await db.insert('pending_operations', operation);
  }
  
  Future<List<Map<String, dynamic>>> getPendingOperations() async {
    final db = await database;
    return await db.query('pending_operations', where: 'synced = 0');
  }
  
  Future<void> markAsSynced(int id) async {
    final db = await database;
    await db.update('pending_operations', {'synced': 1}, where: 'id = ?', whereArgs: [id]);
  }

  Future<dynamic> query(String s) async {}

  // ignore: strict_top_level_inference
  Future<void> insertPatient(patient) async {}

  Future<List<dynamic>> getLocalPatients() async {
    final db = await database;
    return await db.query('patients');
  }
}