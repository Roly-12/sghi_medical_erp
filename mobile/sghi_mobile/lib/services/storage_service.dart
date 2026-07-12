import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../database/sqflite_bootstrap.dart';

class StorageService {
  static Database? _database;
  static bool _initFailed = false;
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  static const Map<String, dynamic> _defaultSettings = {
    'notifications': true,
    'darkMode': false,
    'offlineMode': false,
  };

  /// Paramètres en mémoire quand SQLite n'est pas disponible (web).
  static Map<String, dynamic> _memorySettings = Map<String, dynamic>.from(_defaultSettings);

  Future<Database> get database async {
    if (!isLocalDatabaseSupported || _initFailed) {
      throw StateError('Base locale indisponible sur cette plateforme');
    }
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    String path = join(await getDatabasesPath(), 'sghi_offline.db');
    return await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        // Table patients
        await db.execute('''
          CREATE TABLE patients (
            id TEXT PRIMARY KEY,
            nom TEXT,
            prenom TEXT,
            telephone TEXT,
            email TEXT,
            qr_code TEXT,
            version INTEGER,
            created_at INTEGER,
            last_sync INTEGER
          )
        ''');

        // Table hospitalisations
        await db.execute('''
          CREATE TABLE hospitalisations (
            id TEXT PRIMARY KEY,
            patient_id TEXT,
            lit TEXT,
            medecin TEXT,
            date_entree INTEGER,
            motif TEXT,
            statut TEXT,
            last_sync INTEGER
          )
        ''');

        // Table examens
        await db.execute('''
          CREATE TABLE examens (
            id TEXT PRIMARY KEY,
            patient_id TEXT,
            type_examen TEXT,
            statut TEXT,
            date_prescription INTEGER,
            resultat TEXT,
            last_sync INTEGER
          )
        ''');

        // Table pending operations
        await db.execute('''
          CREATE TABLE pending_operations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            entity TEXT,
            operation TEXT,
            data TEXT,
            timestamp INTEGER
          )
        ''');

        // Index pour performances
        await db.execute(
          'CREATE INDEX idx_patients_name ON patients(nom, prenom)',
        );
        await db.execute(
          'CREATE INDEX idx_hospitalisations_patient ON hospitalisations(patient_id)',
        );
        await db.execute(
          'CREATE INDEX idx_examens_patient ON examens(patient_id)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE patients ADD COLUMN qr_code TEXT');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE settings (
              key TEXT PRIMARY KEY,
              value TEXT
            )
          ''');
        }
      },
    );
  }

  // ========== PATIENTS ==========
  Future<void> savePatients(List<dynamic> patients) async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.transaction((txn) async {
      for (var patient in patients) {
        await txn.insert('patients', {
          'id': patient['id'].toString(),
          'nom': patient['nom'],
          'prenom': patient['prenom'],
          'telephone': patient['telephone'],
          'email': patient['email'],
          'qr_code': patient['qr_code'],
          'version': patient['version'],
          'created_at': DateTime.now().millisecondsSinceEpoch,
          'last_sync': DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, dynamic>>> getLocalPatients({String? search}) async {
    if (!isLocalDatabaseSupported) return [];
    final db = await database;
    if (search != null && search.isNotEmpty) {
      return await db.query(
        'patients',
        where: 'nom LIKE ? OR prenom LIKE ?',
        whereArgs: ['%$search%', '%$search%'],
        orderBy: 'nom ASC',
      );
    }
    return await db.query('patients', orderBy: 'nom ASC');
  }

  Future<Map<String, dynamic>?> getPatientById(String id) async {
    if (!isLocalDatabaseSupported) return null;
    final db = await database;
    final result = await db.query('patients', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? result.first : null;
  }

  // ========== HOSPITALISATIONS ==========
  Future<void> saveHospitalisations(List<dynamic> hospitalisations) async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.transaction((txn) async {
      for (var h in hospitalisations) {
        await txn.insert('hospitalisations', {
          'id': h['id'].toString(),
          'patient_id': h['patient_id'].toString(),
          'lit': h['lit'],
          'medecin': h['medecin'],
          'date_entree': DateTime.parse(
            h['date_entree'],
          ).millisecondsSinceEpoch,
          'motif': h['motif'],
          'statut': h['statut'],
          'last_sync': DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, dynamic>>> getLocalHospitalisations() async {
    if (!isLocalDatabaseSupported) return [];
    final db = await database;
    return await db.query(
      'hospitalisations',
      where: 'statut = ?',
      whereArgs: ['ACTIVE'],
    );
  }

  // ========== EXAMENS ==========
  Future<void> saveExamens(List<dynamic> examens) async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.transaction((txn) async {
      for (var e in examens) {
        await txn.insert('examens', {
          'id': e['id'].toString(),
          'patient_id': e['patient_id'].toString(),
          'type_examen': e['type_examen'],
          'statut': e['statut'],
          'date_prescription': DateTime.parse(
            e['date_prescription'],
          ).millisecondsSinceEpoch,
          'resultat': e['resultat'],
          'last_sync': DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, dynamic>>> getLocalExamens({
    String? patientId,
  }) async {
    if (!isLocalDatabaseSupported) return [];
    final db = await database;
    if (patientId != null) {
      return await db.query(
        'examens',
        where: 'patient_id = ?',
        whereArgs: [patientId],
      );
    }
    return await db.query('examens', orderBy: 'date_prescription DESC');
  }

  // ========== PENDING OPERATIONS ==========
  Future<void> addPendingOperation(
    String entity,
    String operation,
    Map<String, dynamic> data,
  ) async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.insert('pending_operations', {
      'entity': entity,
      'operation': operation,
      'data': jsonEncode(data),
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>> getPendingOperations() async {
    if (!isLocalDatabaseSupported) return [];
    final db = await database;
    return await db.query('pending_operations', orderBy: 'timestamp ASC');
  }

  Future<void> deletePendingOperation(int id) async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.delete('pending_operations', where: 'id = ?', whereArgs: [id]);
  }

  // ========== STATS LOCAUX ==========
  Future<Map<String, dynamic>> getLocalStats() async {
    if (!isLocalDatabaseSupported) {
      return {
        'total_patients': 0,
        'hospitalisations_actives': 0,
        'lits_occupes': 0,
        'taux_occupation': 0,
      };
    }
    final db = await database;
    final patients = await db.query('patients');
    final hospitalisations = await db.query(
      'hospitalisations',
      where: 'statut = ?',
      whereArgs: ['ACTIVE'],
    );

    return {
      'total_patients': patients.length,
      'hospitalisations_actives': hospitalisations.length,
      'lits_occupes': hospitalisations.length,
      'taux_occupation': hospitalisations.isNotEmpty
          ? (hospitalisations.length / 50 * 100).toInt()
          : 0,
    };
  }

  Future<void> init() async {
    if (!isLocalDatabaseSupported) return;
    try {
      await database;
    } catch (e, st) {
      _initFailed = true;
      debugPrint('[SGHI] SQLite local désactivé: $e\n$st');
    }
  }

  Future<void> clearAll() async {
    if (!isLocalDatabaseSupported) {
      _memorySettings = Map<String, dynamic>.from(_defaultSettings);
      return;
    }
    final db = await database;
    await db.delete('patients');
    await db.delete('hospitalisations');
    await db.delete('examens');
    await db.delete('pending_operations');
  }

  // ========== SETTINGS ==========
  Future<Map<String, dynamic>> getSettings() async {
    if (!isLocalDatabaseSupported) {
      return Map<String, dynamic>.from(_memorySettings);
    }
    try {
      final db = await database;
      final result = await db.query('settings');
      if (result.isEmpty) {
        return Map<String, dynamic>.from(_defaultSettings);
      }
      final settings = <String, dynamic>{};
      for (var row in result) {
        final key = row['key'] as String;
        final value = row['value'];
        if (value == 'true') {
          settings[key] = true;
        } else if (value == 'false') {
          settings[key] = false;
        } else {
          settings[key] = value;
        }
      }
      return settings;
    } catch (e, st) {
      debugPrint('[SGHI] Lecture settings locale impossible: $e\n$st');
      return Map<String, dynamic>.from(_memorySettings);
    }
  }

  Future<void> saveSettings(Map<String, dynamic> settings) async {
    if (!isLocalDatabaseSupported) {
      _memorySettings = Map<String, dynamic>.from(settings);
      return;
    }
    try {
      final db = await database;
      await db.delete('settings');
      for (var entry in settings.entries) {
        await db.insert('settings', {
          'key': entry.key,
          'value': entry.value.toString(),
        });
      }
    } catch (e, st) {
      debugPrint('[SGHI] Sauvegarde settings locale impossible: $e\n$st');
      _memorySettings = Map<String, dynamic>.from(settings);
    }
  }

  Future<void> clearCache() async {
    if (!isLocalDatabaseSupported) return;
    final db = await database;
    await db.delete('patients');
    await db.delete('hospitalisations');
    await db.delete('examens');
  }
}
