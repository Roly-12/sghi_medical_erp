import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/site_settings_service.dart';
import '../widgets/app_scaffold.dart';

/// Équivalent `BookAppointment.vue` — étapes : Médecin → Date & heure → Confirmation.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _api = ApiService();
  final _motifController = TextEditingController();

  static const _steps = ['Médecin', 'Date & heure', 'Confirmation'];

  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _mesRdvs = [];
  List<String> _creneaux = [];
  int? _medecinId;
  int _step = 0;
  late String _date;
  String? _selectedSlot;
  String _manualTime = '';
  bool _loading = true;
  bool _loadingSlots = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now().toIso8601String().substring(0, 10);
    _load();
  }

  @override
  void dispose() {
    _motifController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _doctors = await _api.getPublicDoctors();
    } catch (_) {
      _error = 'Impossible de charger les médecins.';
      _doctors = [];
    }
    try {
      if (await AuthService.isAuthenticated()) {
        _mesRdvs = await _api.getMesRendezVous();
      } else {
        _mesRdvs = [];
      }
    } catch (_) {
      _mesRdvs = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadCreneaux() async {
    if (_medecinId == null || _date.isEmpty) {
      setState(() => _creneaux = []);
      return;
    }
    setState(() => _loadingSlots = true);
    _selectedSlot = null;
    try {
      _creneaux = await _api.getMedecinCreneaux(_medecinId!, _date);
      if (_step < 1) _step = 1;
    } catch (_) {
      _creneaux = [];
    }
    if (mounted) setState(() => _loadingSlots = false);
  }

  void _onMedecinChanged(int? id) {
    setState(() {
      _medecinId = id;
      _step = id != null ? 1 : 0;
      _selectedSlot = null;
      _manualTime = '';
    });
    if (id != null) _loadCreneaux();
  }

  String _formatSlot(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _submit() async {
    if (!await AuthService.isAuthenticated()) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Connexion requise'),
          content: const Text('Connectez-vous pour confirmer votre rendez-vous.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushNamed(ctx, '/login');
              },
              child: const Text('Se connecter'),
            ),
          ],
        ),
      );
      return;
    }
    var dateHeure = _selectedSlot;
    if ((dateHeure == null || dateHeure.isEmpty) && _manualTime.isNotEmpty) {
      final parsed = DateTime.tryParse('${_date}T$_manualTime');
      if (parsed == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Heure invalide. Utilisez le format HH:MM')),
        );
        return;
      }
      dateHeure = parsed.toUtc().toIso8601String();
    }
    if (_medecinId == null || dateHeure == null || dateHeure.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisissez un médecin et un créneau (ou une heure)')),
      );
      return;
    }
    if (_motifController.text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indiquez le motif de consultation')),
      );
      return;
    }
    try {
      await _api.createRendezVous({
        'medecin_id': _medecinId,
        'date_heure': dateHeure,
        'motif': _motifController.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demande de rendez-vous envoyée — confirmation par email')),
        );
        _motifController.clear();
        _selectedSlot = null;
        _manualTime = '';
        _step = 0;
        _medecinId = null;
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  String _statutLabel(String? s) {
    const m = {'DEMANDE': 'En attente', 'CONFIRME': 'Confirmé', 'ANNULE': 'Annulé', 'TERMINE': 'Terminé'};
    return m[s] ?? s ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final primary = SiteSettingsService.instance.primaryColor;
    return AppScaffold(
      title: 'Prendre un rendez-vous',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Choisissez un médecin et un créneau — connexion requise à la confirmation.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  _stepIndicator(primary),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                      child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Médecin', style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Choisir un praticien'),
                            initialValue: _medecinId,
                            items: _doctors
                                .map((m) => DropdownMenuItem(
                                      value: (m['id'] as num).toInt(),
                                      child: Text('Dr ${m['nom'] ?? ''} ${m['prenom'] ?? ''} — ${m['specialite'] ?? ''}'),
                                    ))
                                .toList(),
                            onChanged: _onMedecinChanged,
                          ),
                          if (_step >= 1 && _medecinId != null) ...[
                            const SizedBox(height: 16),
                            const Text('Date', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            TextFormField(
                              decoration: const InputDecoration(border: OutlineInputBorder()),
                              initialValue: _date,
                              onChanged: (v) {
                                _date = v;
                                _loadCreneaux();
                              },
                            ),
                          ],
                          if (_step >= 1 && _medecinId != null) ...[
                            const SizedBox(height: 16),
                            if (_loadingSlots)
                              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                            else if (_creneaux.isNotEmpty) ...[
                              const Text('Créneau disponible', style: TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _creneaux.map((c) {
                                  final selected = _selectedSlot == c;
                                  return ChoiceChip(
                                    label: Text(_formatSlot(c)),
                                    selected: selected,
                                    onSelected: (_) => setState(() {
                                      _selectedSlot = c;
                                      _step = 2;
                                      _manualTime = '';
                                    }),
                                  );
                                }).toList(),
                              ),
                            ] else if (_date.isNotEmpty) ...[
                              const Text('Heure souhaitée', style: TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              TextFormField(
                                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'HH:MM'),
                                initialValue: _manualTime,
                                onChanged: (v) => setState(() {
                                  _manualTime = v;
                                  if (v.isNotEmpty) _step = 2;
                                }),
                              ),
                            ],
                          ],
                          if (_step >= 2 || _manualTime.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text('Motif de consultation', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _motifController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                hintText: 'Décrivez brièvement le motif de votre visite…',
                              ),
                              maxLines: 3,
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.check_circle),
                            label: const Text('Confirmer le rendez-vous'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_mesRdvs.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('Mes rendez-vous', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ..._mesRdvs.map((r) => Card(
                          child: ListTile(
                            leading: CircleAvatar(backgroundColor: primary.withValues(alpha: 0.12), child: Icon(Icons.event, color: primary)),
                            title: Text(r['medecin']?.toString() ?? ''),
                            subtitle: Text(r['date_heure']?.toString() ?? ''),
                            trailing: Chip(label: Text(_statutLabel(r['statut']?.toString()))),
                          ),
                        )),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _stepIndicator(Color primary) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_steps.length, (i) {
        final active = _step >= i;
        return Row(
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: active ? primary : Colors.grey.shade300,
                  child: Text('${i + 1}', style: TextStyle(fontSize: 11, color: active ? Colors.white : Colors.grey.shade700, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 4),
                Text(_steps[i], style: TextStyle(fontSize: 10, color: active ? primary : Colors.grey, fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
              ],
            ),
            if (i < _steps.length - 1)
              Container(width: 24, height: 2, margin: const EdgeInsets.only(bottom: 16, left: 4, right: 4), color: Colors.grey.shade300),
          ],
        );
      }),
    );
  }
}
