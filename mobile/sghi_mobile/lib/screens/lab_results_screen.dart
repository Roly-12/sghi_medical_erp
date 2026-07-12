import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../database/sqflite_bootstrap.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class LabResultsScreen extends StatefulWidget {
  const LabResultsScreen({super.key});

  @override
  State<LabResultsScreen> createState() => _LabResultsScreenState();
}

class _LabResultsScreenState extends State<LabResultsScreen> {
  final _apiService = ApiService();
  final _storageService = StorageService();

  List<Map<String, dynamic>> _examens = [];
  bool _isLoading = true;
  bool _isOffline = false;
  String? _error;
  String? _selectedPatientId;

  @override
  void initState() {
    super.initState();
    _loadExamens();
  }

  Future<void> _loadExamens() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _apiService.getExamens();
      _examens = response;
      if (isLocalDatabaseSupported) {
        try {
          await _storageService.saveExamens(response);
        } catch (_) {}
      }
      _isOffline = false;
    } catch (e) {
      if (isLocalDatabaseSupported && !kIsWeb) {
        _isOffline = true;
        try {
          _examens = await _storageService.getLocalExamens(patientId: _selectedPatientId);
        } catch (_) {
          _examens = [];
          _error = 'Impossible de charger les examens.';
        }
      } else {
        _isOffline = false;
        _examens = [];
        _error = 'Impossible de charger les examens. Vérifiez votre connexion.';
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Color _getStatusColor(String statut) {
    switch (statut) {
      case 'VALIDE':
        return Colors.green;
      case 'PUBLIE':
        return Colors.blue;
      case 'ANALYSE':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Color _getStatusBackgroundColor(String statut) {
    final statusColor = _getStatusColor(statut);
    // ignore: deprecated_member_use
    final colorValue = statusColor.value;
    return Color.fromRGBO(
      (colorValue >> 16) & 0xFF,
      (colorValue >> 8) & 0xFF,
      colorValue & 0xFF,
      0.2,
    );
  }

  String _getStatusText(String statut) {
    switch (statut) {
      case 'PRESCRIT':
        return 'Prescrit';
      case 'EN_COURS':
        return 'En cours';
      case 'ANALYSE':
        return 'En analyse';
      case 'VALIDE':
        return 'Validé';
      case 'PUBLIE':
        return 'Publié';
      default:
        return statut;
    }
  }

  String _shortDate(dynamic value) {
    final text = value?.toString() ?? '';
    if (text.length >= 10) return text.substring(0, 10);
    return text.isEmpty ? 'N/A' : text;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Résultats Laboratoire'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          if (_isOffline)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.offline_bolt, color: Colors.orange),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadExamens,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(onPressed: _loadExamens, child: const Text('Réessayer')),
                      ],
                    ),
                  ),
                )
              : _examens.isEmpty
                  ? const Center(child: Text('Aucun examen trouvé'))
                  : RefreshIndicator(
                      onRefresh: _loadExamens,
                      child: ListView.builder(
                        itemCount: _examens.length,
                        itemBuilder: (context, index) {
                          final examen = _examens[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ExpansionTile(
                              leading: CircleAvatar(
                                backgroundColor: _getStatusBackgroundColor(examen['statut']?.toString() ?? ''),
                                child: Icon(
                                  Icons.science,
                                  color: _getStatusColor(examen['statut']?.toString() ?? ''),
                                ),
                              ),
                              title: Text(examen['type_examen']?.toString() ?? 'Examen'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Patient: ${examen['patient'] ?? '—'}'),
                                  const SizedBox(height: 4),
                                  Chip(
                                    label: Text(_getStatusText(examen['statut']?.toString() ?? '')),
                                    backgroundColor: _getStatusBackgroundColor(examen['statut']?.toString() ?? ''),
                                    labelStyle: TextStyle(
                                      color: _getStatusColor(examen['statut']?.toString() ?? ''),
                                      fontSize: 11,
                                    ),
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ],
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Divider(),
                                      _buildInfoRow('Date prescription', _shortDate(examen['date_prescription'])),
                                      const SizedBox(height: 8),
                                      _buildInfoRow('Médecin prescripteur', examen['medecin']?.toString() ?? 'N/A'),
                                      if (examen['resultat'] != null) ...[
                                        const Divider(),
                                        const Text('Résultats', style: TextStyle(fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(examen['resultat'].toString()),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}
