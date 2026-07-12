import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../models/patient.dart';
import '../widgets/app_scaffold.dart';

class PatientsScreen extends StatefulWidget {
  const PatientsScreen({super.key});

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  final _apiService = ApiService();
  final _storageService = StorageService();
  final _searchCtrl = TextEditingController();

  List<Patient> _allPatients = [];
  bool _isLoading = true;
  bool _isOffline = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Patient> get _filteredPatients {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _allPatients;
    return _allPatients.where((p) {
      final full = '${p.nom} ${p.prenom}'.toLowerCase();
      return full.contains(q) ||
          p.nom.toLowerCase().contains(q) ||
          p.prenom.toLowerCase().contains(q) ||
          p.telephone.toLowerCase().contains(q) ||
          p.email.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _loadPatients() async {
    setState(() => _isLoading = true);

    try {
      final response = await _apiService.getPatients();
      _allPatients = response.map((p) => Patient.fromJson(p)).toList();
      await _storageService.savePatients(response);
      _isOffline = false;
    } catch (_) {
      _isOffline = true;
      final localPatients = await _storageService.getLocalPatients();
      _allPatients = localPatients.map((p) => Patient.fromJson(p)).toList();
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _syncPending() async {
    final pending = await _storageService.getPendingOperations();
    for (final op in pending) {
      try {
        await _apiService.syncPendingOperation(op);
        await _storageService.deletePendingOperation(op['id']);
      } catch (e) {
        debugPrint('Sync error: $e');
      }
    }
    await _loadPatients();
  }

  void _showPatientQR(Patient patient) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                patient.fullName,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: patient.id.toString(),
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 16),
              Text('ID: #${patient.id}'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fermer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patients = _filteredPatients;

    return AppScaffold(
      title: 'Patients',
      variant: 'staff',
      actions: [
        if (_isOffline)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.offline_bolt, color: Colors.orange),
          ),
        IconButton(
          icon: const Icon(Icons.sync),
          onPressed: _syncPending,
        ),
      ],
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final created = await Navigator.pushNamed(context, AppRoutes.patientForm);
          if (created == true) _loadPatients();
        },
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Rechercher (nom, téléphone, email)…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
          if (_isOffline)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_off, size: 16, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Text(
                    'Mode hors ligne — filtre local',
                    style: TextStyle(color: Colors.orange.shade700, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (!_isLoading && _searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${patients.length} résultat(s) sur ${_allPatients.length}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : patients.isEmpty
                    ? Center(
                        child: Text(
                          _searchQuery.isEmpty
                              ? 'Aucun patient'
                              : 'Aucun patient pour « $_searchQuery »',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: patients.length,
                        itemBuilder: (context, index) {
                          final patient = patients[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text(
                                  patient.prenom.isNotEmpty
                                      ? patient.prenom[0].toUpperCase()
                                      : '?',
                                ),
                              ),
                              title: Text(patient.fullName),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(patient.telephone),
                                  if (patient.email.isNotEmpty)
                                    Text(patient.email, style: const TextStyle(fontSize: 12)),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.qr_code),
                                    onPressed: () => _showPatientQR(patient),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    onPressed: () {
                                      Navigator.pushNamed(
                                        context,
                                        AppRoutes.patientDetail,
                                        arguments: patient.id.toString(),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
