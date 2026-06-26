import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class MedecinAgendaScreen extends StatefulWidget {
  const MedecinAgendaScreen({super.key});

  @override
  State<MedecinAgendaScreen> createState() => _MedecinAgendaScreenState();
}

class _MedecinAgendaScreenState extends State<MedecinAgendaScreen> {
  final _apiService = ApiService();

  List<dynamic> _appointments = [];
  bool _isLoading = true;
  String _selectedFilter = 'Tous';

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  Future<void> _loadAppointments() async {
    setState(() => _isLoading = true);
    try {
      final appointments = await _apiService.getStaffRendezVous(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      setState(() {
        _appointments = appointments;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Mon Agenda',
      variant: 'staff',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children:
                          [
                            'Tous',
                            'DEMANDE',
                            'CONFIRME',
                            'ANNULE',
                            'TERMINE',
                          ].map((filter) {
                            final isSelected = _selectedFilter == filter;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(filter),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() => _selectedFilter = filter);
                                  _loadAppointments();
                                },
                                selectedColor: Colors.indigo,
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _appointments.isEmpty
                ? const Center(child: Text('Aucun rendez-vous'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _appointments.length,
                    itemBuilder: (context, index) {
                      final rdv = _appointments[index];
                      return _appointmentCard(rdv);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _appointmentCard(dynamic rdv) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      leading: Icon(
        _getStatusIcon(rdv['statut']),
        color: _getStatusColor(rdv['statut']),
      ),
      title: Text(rdv['patient'] ?? 'Patient inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rdv['date_heure'] ?? ''),
          Text(rdv['motif'] ?? '', style: const TextStyle(fontSize: 12)),
        ],
      ),
      trailing: Chip(
        label: Text(rdv['statut'] ?? ''),
        backgroundColor: _getStatusColor(rdv['statut']).withValues(alpha: 0.1),
      ),
    ),
  );

  IconData _getStatusIcon(String? statut) {
    switch (statut) {
      case 'DEMANDE':
        return Icons.pending;
      case 'CONFIRME':
        return Icons.check_circle;
      case 'ANNULE':
        return Icons.cancel;
      case 'TERMINE':
        return Icons.done_all;
      default:
        return Icons.event;
    }
  }

  Color _getStatusColor(String? statut) {
    switch (statut) {
      case 'DEMANDE':
        return Colors.orange;
      case 'CONFIRME':
        return Colors.green;
      case 'ANNULE':
        return Colors.red;
      case 'TERMINE':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}
