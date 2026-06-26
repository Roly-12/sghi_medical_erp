import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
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
  String? _selectedPatientId;

  @override
  void initState() {
    super.initState();
    _loadExamens();
  }

  Future<void> _loadExamens() async {
    setState(() => _isLoading = true);
    
    try {
      final response = await _apiService.getExamens();
      _examens = response;
      await _storageService.saveExamens(response);
      _isOffline = false;
    } catch (e) {
      _isOffline = true;
      _examens = await _storageService.getLocalExamens(patientId: _selectedPatientId);
    }
    
    setState(() => _isLoading = false);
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
          : _examens.isEmpty
              ? const Center(child: Text('Aucun examen trouvé'))
              : ListView.builder(
                  itemCount: _examens.length,
                  itemBuilder: (context, index) {
                    final examen = _examens[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          backgroundColor: _getStatusBackgroundColor(examen['statut']),
                          child: Icon(
                            Icons.science,
                            color: _getStatusColor(examen['statut']),
                          ),
                        ),
                        title: Text(examen['type_examen'] ?? 'Examen'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Patient: ${examen['patient']}'),
                            const SizedBox(height: 4),
                            Chip(
                              label: Text(_getStatusText(examen['statut'])),
                              backgroundColor: _getStatusBackgroundColor(examen['statut']),
                              labelStyle: TextStyle(
                                color: _getStatusColor(examen['statut']),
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
                                _buildInfoRow('Date prescription', examen['date_prescription']?.substring(0, 10) ?? 'N/A'),
                                const SizedBox(height: 8),
                                _buildInfoRow('Médecin prescripteur', examen['medecin'] ?? 'N/A'),
                                const SizedBox(height: 8),
                                if (examen['resultat'] != null) ...[
                                  const Divider(),
                                  const Text(
                                    'Résultats',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(examen['resultat']),
                                  ),
                                ],
                                Row(
                                  children: [
                                    if (examen['statut'] == 'PRESCRIT' || examen['statut'] == 'EN_COURS')
                                      TextButton(
                                        onPressed: () async {
                                          await _apiService.affecterExamen(examen['id'] as int);
                                          await _loadExamens();
                                        },
                                        child: const Text('Affecter'),
                                      ),
                                    if (examen['statut'] == 'ANALYSE' || examen['statut'] == 'EN_COURS')
                                      TextButton(
                                        onPressed: () async {
                                          await _apiService.validerExamenBiologiste(examen['id'] as int);
                                          await _loadExamens();
                                        },
                                        child: const Text('Valider bio'),
                                      ),
                                    if (examen['statut'] == 'VALIDE')
                                      TextButton(
                                        onPressed: () async {
                                          await _apiService.publierExamen(examen['id'] as int);
                                          await _loadExamens();
                                        },
                                        child: const Text('Publier'),
                                      ),
                                  ],
                                ),
                                if (examen['statut'] == 'PUBLIE' || examen['statut'] == 'VALIDE')
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: ElevatedButton.icon(
                                      onPressed: () async {
                                        final url = Uri.parse(_apiService.getExamenPdfUrl(examen['id'] as int));
                                        if (await canLaunchUrl(url)) {
                                          await launchUrl(url, mode: LaunchMode.externalApplication);
                                        }
                                      },
                                      icon: const Icon(Icons.picture_as_pdf),
                                      label: const Text('Compte-rendu PDF'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.indigo,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
  }
}