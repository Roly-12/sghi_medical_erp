import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../database/sqflite_bootstrap.dart';
import '../services/api_service.dart';

class PatientProvider extends ChangeNotifier {
  List<dynamic> _patients = [];
  bool _isLoading = false;
  bool _isOffline = false;

  List<dynamic> get patients => _patients;
  bool get isLoading => _isLoading;
  bool get isOffline => _isOffline;

  final _api = ApiService();
  final DatabaseHelper _db = DatabaseHelper.instance;

  Future<void> fetchPatients() async {
    _isLoading = true;
    notifyListeners();

    try {
      _patients = await _api.getPatients();
      _isOffline = false;

      if (isLocalDatabaseSupported) {
        for (final patient in _patients) {
          await _db.insertPatient(patient);
        }
      }
    } catch (_) {
      _isOffline = true;
      if (isLocalDatabaseSupported) {
        try {
          _patients = await _db.getLocalPatients();
        } catch (_) {
          _patients = [];
        }
      } else {
        _patients = [];
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addPatientOffline(Map<String, dynamic> patient) async {
    if (!isLocalDatabaseSupported) return;
    await _db.insertPendingOperation({
      'entityType': 'patient',
      'operation': 'CREATE',
      'data': patient,
    }, entityType: '');
    await syncPendingOperations();
    await fetchPatients();
  }

  Future<void> syncPendingOperations() async {
    if (!isLocalDatabaseSupported) return;
    final pending = await _db.getPendingOperations();

    for (final op in pending) {
      try {
        await _api.pushSyncOperation(
          op['entity_type']?.toString() ?? '',
          op['operation']?.toString() ?? '',
          op['data'],
        );
        await _db.markAsSynced(op['id'] as int);
      } catch (_) {}
    }
  }
}
