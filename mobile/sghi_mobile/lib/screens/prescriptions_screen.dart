import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class PrescriptionsScreen extends StatefulWidget {
  const PrescriptionsScreen({super.key});

  @override
  State<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends State<PrescriptionsScreen> {
  final _apiService = ApiService();

  List<dynamic> _prescriptions = [];
  bool _isLoading = true;
  String _selectedFilter = 'Tous';

  @override
  void initState() {
    super.initState();
    _loadPrescriptions();
  }

  Future<void> _loadPrescriptions() async {
    setState(() => _isLoading = true);
    try {
      final prescriptions = await _apiService.getStaffPrescriptions(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      setState(() {
        _prescriptions = prescriptions;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  Future<void> _validatePrescription(dynamic prescription) async {
    try {
      await _apiService.validatePrescription(prescription['id']);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ordonnance validée')));
      _loadPrescriptions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur lors de la validation')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Ordonnances',
      variant: 'staff',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', 'BROUILLON', 'VALIDEE', 'ANNULEE'].map((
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
                        _loadPrescriptions();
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
                : _prescriptions.isEmpty
                ? const Center(child: Text('Aucune ordonnance'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _prescriptions.length,
                    itemBuilder: (context, index) {
                      final prescription = _prescriptions[index];
                      return _prescriptionCard(prescription);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _prescriptionCard(dynamic prescription) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      leading: Icon(
        _getStatusIcon(prescription['statut']),
        color: _getStatusColor(prescription['statut']),
      ),
      title: Text(prescription['patient'] ?? 'Patient inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Médecin: ${prescription['medecin'] ?? 'N/A'}'),
          Text(prescription['created_at'] ?? ''),
        ],
      ),
      trailing: Chip(
        label: Text(prescription['statut'] ?? ''),
        backgroundColor: _getStatusColor(
          prescription['statut'],
        ).withValues(alpha: 0.1),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prescription['instructions'] != null) ...[
                const Text(
                  'Instructions:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(prescription['instructions']),
                const SizedBox(height: 8),
              ],
              const Text(
                'Médicaments:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (prescription['lignes'] != null)
                ...List.generate(
                  (prescription['lignes'] as List).length,
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            prescription['lignes'][i]['produit'] ?? 'Produit',
                          ),
                        ),
                        Text('x${prescription['lignes'][i]['quantite'] ?? 0}'),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (prescription['statut'] == 'BROUILLON')
                ElevatedButton.icon(
                  onPressed: () => _validatePrescription(prescription),
                  icon: const Icon(Icons.check),
                  label: const Text('Valider l\'ordonnance'),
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
      case 'BROUILLON':
        return Icons.edit;
      case 'VALIDEE':
        return Icons.check_circle;
      case 'ANNULEE':
        return Icons.cancel;
      default:
        return Icons.medication;
    }
  }

  Color _getStatusColor(String? statut) {
    switch (statut) {
      case 'BROUILLON':
        return Colors.orange;
      case 'VALIDEE':
        return Colors.green;
      case 'ANNULEE':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
