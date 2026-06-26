import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class ConsultationsScreen extends StatefulWidget {
  const ConsultationsScreen({super.key});

  @override
  State<ConsultationsScreen> createState() => _ConsultationsScreenState();
}

class _ConsultationsScreenState extends State<ConsultationsScreen> {
  final _apiService = ApiService();

  List<dynamic> _consultations = [];
  bool _isLoading = true;
  String _selectedFilter = 'Tous';

  @override
  void initState() {
    super.initState();
    _loadConsultations();
  }

  Future<void> _loadConsultations() async {
    setState(() => _isLoading = true);
    try {
      final consultations = await _apiService.getStaffConsultations(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      setState(() {
        _consultations = consultations;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  Future<void> _closeConsultation(dynamic consultation) async {
    try {
      await _apiService.closeConsultation(consultation['id']);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Consultation clôturée')));
      _loadConsultations();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur lors de la clôture')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Consultations',
      variant: 'staff',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', 'EN_COURS', 'CLOTUREE', 'ANNULEE'].map((
                  filter,
                ) {
                  final isSelected = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(filter),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() => _selectedFilter = filter);
                        _loadConsultations();
                      },
                      selectedColor: Colors.indigo,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _consultations.isEmpty
                ? const Center(child: Text('Aucune consultation'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _consultations.length,
                    itemBuilder: (context, index) {
                      final consultation = _consultations[index];
                      return _consultationCard(consultation);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _consultationCard(dynamic consultation) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      leading: Icon(
        _getStatusIcon(consultation['statut']),
        color: _getStatusColor(consultation['statut']),
      ),
      title: Text(consultation['patient'] ?? 'Patient inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Médecin: ${consultation['medecin'] ?? 'N/A'}'),
          Text(consultation['date_heure'] ?? ''),
        ],
      ),
      trailing: Chip(
        label: Text(consultation['statut'] ?? ''),
        backgroundColor: _getStatusColor(
          consultation['statut'],
        ).withValues(alpha: 0.1),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (consultation['motif'] != null) ...[
                const Text(
                  'Motif:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(consultation['motif']),
                const SizedBox(height: 8),
              ],
              if (consultation['diagnostic'] != null) ...[
                const Text(
                  'Diagnostic:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(consultation['diagnostic']),
                const SizedBox(height: 8),
              ],
              if (consultation['traitement'] != null) ...[
                const Text(
                  'Traitement:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(consultation['traitement']),
                const SizedBox(height: 12),
              ],
              if (consultation['statut'] == 'EN_COURS')
                ElevatedButton.icon(
                  onPressed: () => _closeConsultation(consultation),
                  icon: const Icon(Icons.check),
                  label: const Text('Clôturer la consultation'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  IconData _getStatusIcon(String? statut) {
    switch (statut) {
      case 'EN_COURS':
        return Icons.medical_services;
      case 'CLOTUREE':
        return Icons.check_circle;
      case 'ANNULEE':
        return Icons.cancel;
      default:
        return Icons.event;
    }
  }

  Color _getStatusColor(String? statut) {
    switch (statut) {
      case 'EN_COURS':
        return Colors.blue;
      case 'CLOTUREE':
        return Colors.green;
      case 'ANNULEE':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
