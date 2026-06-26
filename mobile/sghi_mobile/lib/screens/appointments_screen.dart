import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _mesRdvs = [];
  List<String> _creneaux = [];
  int? _medecinId;
  String _date = DateTime.now().toIso8601String().substring(0, 10);
  String? _selectedSlot;
  final _motifController = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _doctors = await _api.getPublicDoctors();
      _mesRdvs = await _api.getMesRendezVous();
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _loadCreneaux() async {
    if (_medecinId == null) return;
    _creneaux = await _api.getMedecinCreneaux(_medecinId!, _date);
    setState(() {});
  }

  Future<void> _submit() async {
    if (_medecinId == null || _selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisissez un médecin et un créneau')),
      );
      return;
    }
    try {
      await _api.createRendezVous({
        'medecin_id': _medecinId,
        'date_heure': _selectedSlot,
        'motif': _motifController.text,
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Rendez-vous demandé')));
        _motifController.clear();
        _selectedSlot = null;
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rendez-vous'),
        backgroundColor: Colors.indigo,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(
                    labelText: 'Médecin',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: _medecinId,
                  items: _doctors
                      .map(
                        (m) => DropdownMenuItem(
                          value: m['id'] as int,
                          child: Text(
                            'Dr ${m['nom']} — ${m['specialite'] ?? ''}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    _medecinId = v;
                    _loadCreneaux();
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: _date,
                  onChanged: (v) {
                    _date = v;
                    _loadCreneaux();
                  },
                ),
                const SizedBox(height: 12),
                if (_creneaux.isNotEmpty) ...[
                  const Text(
                    'Créneaux disponibles',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Wrap(
                    spacing: 8,
                    children: _creneaux.map((c) {
                      final selected = _selectedSlot == c;
                      return ChoiceChip(
                        label: Text(
                          DateTime.parse(
                            c,
                          ).toLocal().toString().substring(11, 16),
                        ),
                        selected: selected,
                        onSelected: (_) => setState(() => _selectedSlot = c),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _motifController,
                  decoration: const InputDecoration(
                    labelText: 'Motif',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _submit,
                  child: const Text('Demander le RDV'),
                ),
                const Divider(height: 32),
                const Text(
                  'Mes rendez-vous',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                ..._mesRdvs.map(
                  (r) => ListTile(
                    title: Text(r['medecin']?.toString() ?? ''),
                    subtitle: Text(r['date_heure']?.toString() ?? ''),
                    trailing: Chip(label: Text(r['statut']?.toString() ?? '')),
                  ),
                ),
              ],
            ),
    );
  }
}
