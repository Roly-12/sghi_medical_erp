import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../database/database_helper.dart';

class PatientProvider extends ChangeNotifier {
  List<dynamic> _patients = [];
  bool _isLoading = false;
  bool _isOffline = false;
  
  List<dynamic> get patients => _patients;
  bool get isLoading => _isLoading;
  bool get isOffline => _isOffline;
  
  //final Dio _dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000/api/v1/'));
  final Dio _dio = Dio(BaseOptions(
  baseUrl: 'http://192.168.1.83:8000/api/v1/',
  ));
  final DatabaseHelper _db = DatabaseHelper.instance;
  
  Future<void> fetchPatients() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final response = await _dio.get('/patients/');
      _patients = response.data;
      _isOffline = false;
      
      // Sauvegarde locale
      for (var patient in _patients) {
        await _db.insertPatient(patient);
      }
      
    } catch (e) {
      _isOffline = true;
      // Récupérer depuis SQLite
      _patients = await _db.getLocalPatients();
    }
    
    _isLoading = false;
    notifyListeners();
  }
  
  Future<void> addPatientOffline(Map<String, dynamic> patient) async {
    // Stocker localement
    await _db.insertPendingOperation({
      'entityType': 'patient',
      'operation': 'CREATE',
      'data': patient,
    }, entityType: '');
    
    // Essayer de sync si connecté
    await syncPendingOperations();
    await fetchPatients();
  }
  
  Future<void> syncPendingOperations() async {
    final pending = await _db.getPendingOperations();
    
    for (var op in pending) {
      try {
        await _dio.post('/sync/push', data: {
          'entity_type': op['entity_type'],
          'operation': op['operation'],
          'data': op['data'],
        });
        await _db.markAsSynced(op['id']);
      } catch (e) {
        // ignore: avoid_print
        print('Sync failed: $e');
      }
    }
  }
}