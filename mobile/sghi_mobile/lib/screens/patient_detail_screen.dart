import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';

class PatientDetailScreen extends StatefulWidget {
  const PatientDetailScreen({super.key});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  final _api = ApiService();
  Map<String, dynamic>? _patient;
  bool _loading = true;
  String? _error;
  String? _loadedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = _resolvePatientKey(ModalRoute.of(context)?.settings.arguments);
    if (id == null) {
      setState(() {
        _error = 'Identifiant patient manquant';
        _loading = false;
      });
      return;
    }
    if (id != _loadedKey) {
      _loadedKey = id;
      _load(id);
    }
  }

  String? _resolvePatientKey(dynamic args) {
    if (args == null) return null;
    if (args is String && args.isNotEmpty) return args;
    if (args is int) return args.toString();
    if (args is Map) {
      final fromMap = args['id'] ?? args['patient_id'] ?? args['uuid'];
      if (fromMap != null) return fromMap.toString();
    }
    return args.toString();
  }

  Future<void> _load(String idOrUuid) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = idOrUuid.contains('-')
          ? await _api.getPatientByUuid(idOrUuid)
          : await _api.getPatientById(idOrUuid);
      if (!mounted) return;
      setState(() {
        _patient = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Patient introuvable';
        _loading = false;
      });
    }
  }

  Future<void> _edit() async {
    if (_patient == null) return;
    final updated = await Navigator.pushNamed(context, AppRoutes.patientForm, arguments: _patient);
    if (updated == true && _loadedKey != null) _load(_loadedKey!);
  }

  Future<void> _delete() async {
    final id = parseId(_patient?['id']);
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le patient ?'),
        content: const Text('Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final res = await _api.deletePatient(id);
    if (!mounted) return;
    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['error']?.toString() ?? 'Suppression impossible')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patientId = parseId(_patient?['id']);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dossier patient'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          if (patientId != null)
            IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit), onPressed: _edit),
          if (patientId != null)
            IconButton(tooltip: 'Consultations', icon: const Icon(Icons.medical_services), onPressed: () {
              Navigator.pushNamed(context, AppRoutes.consultations, arguments: {'patient_id': patientId});
            }),
          if (patientId != null)
            IconButton(tooltip: 'Prescriptions', icon: const Icon(Icons.medication), onPressed: () {
              Navigator.pushNamed(context, AppRoutes.prescriptions, arguments: {'patient_id': patientId});
            }),
          if (patientId != null)
            IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: Colors.indigo.shade100,
                        child: Text(
                          (_patient?['prenom']?.toString() ?? '?').substring(0, 1).toUpperCase(),
                          style: const TextStyle(fontSize: 32, color: Colors.indigo),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${_patient?['prenom'] ?? ''} ${_patient?['nom'] ?? ''}'.trim(),
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      if (_patient?['telephone'] != null) Text('Tél. ${_patient!['telephone']}'),
                      if (_patient?['email'] != null) Text('Email ${_patient!['email']}'),
                      if (_patient?['version'] != null) Text('Version dossier : ${_patient!['version']}'),
                      if (_patient?['date_naissance'] != null) Text('Né(e) le ${_patient!['date_naissance']}'),
                      if (_patient?['groupe_sanguin'] != null) Text('Groupe sanguin ${_patient!['groupe_sanguin']}'),
                    ],
                  ),
                ),
    );
  }
}
