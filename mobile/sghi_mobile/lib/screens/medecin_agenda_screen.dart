import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/sse_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Agenda médecin — parité `AppointmentsStaff.vue` (confirmer, attente, décaler, terminer, annuler).
class MedecinAgendaScreen extends StatefulWidget {
  const MedecinAgendaScreen({super.key});

  @override
  State<MedecinAgendaScreen> createState() => _MedecinAgendaScreenState();
}

class _MedecinAgendaScreenState extends State<MedecinAgendaScreen> {
  final _api = ApiService();
  final _sse = SseService();

  List<Map<String, dynamic>> _appointments = [];
  bool _loading = true;
  String _selectedFilter = 'Tous';
  int? _busyId;
  Map<String, dynamic>? _decaleTarget;
  DateTime _nouvelleDate = DateTime.now().add(const Duration(days: 1));

  @override
  void initState() {
    super.initState();
    _loadAppointments();
    _sse.connect();
    _sse.events.listen((e) {
      if (mounted && e.type == 'rdv') _loadAppointments();
    });
  }

  @override
  void dispose() {
    _sse.dispose();
    super.dispose();
  }

  Future<void> _loadAppointments() async {
    setState(() => _loading = true);
    try {
      _appointments = await _api.getStaffRendezVous(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
    } catch (_) {
      _appointments = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _action(int id, String action) async {
    setState(() => _busyId = id);
    try {
      await _api.staffRdvAction(id, action);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('RDV ${ _labelAction(action)}')),
      );
      await _loadAppointments();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Action impossible')),
        );
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  String _labelAction(String a) {
    switch (a) {
      case 'confirmer':
        return 'confirmé';
      case 'annuler':
        return 'annulé';
      case 'terminer':
        return 'terminé';
      case 'attente':
        return 'mis en attente';
      default:
        return a;
    }
  }

  Future<void> _submitDecale() async {
    if (_decaleTarget == null) return;
    final id = parseIdOrThrow(_decaleTarget!['id']);
    setState(() => _busyId = id);
    try {
      final iso = _nouvelleDate.toIso8601String();
      await _api.decalerRdv(id, iso);
      if (!mounted) return;
      setState(() => _decaleTarget = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('RDV reporté — le patient sera notifié')),
      );
      await _loadAppointments();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report impossible')),
        );
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Mon Agenda',
      variant: 'staff',
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Tous', 'DEMANDE', 'CONFIRME', 'ANNULE', 'TERMINE'].map((filter) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(filter),
                          selected: _selectedFilter == filter,
                          onSelected: (_) {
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
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadAppointments,
                        child: _appointments.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 120),
                                  Center(child: Text('Aucun rendez-vous')),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: _appointments.length,
                                itemBuilder: (_, i) => _card(_appointments[i]),
                              ),
                      ),
              ),
            ],
          ),
          if (_decaleTarget != null) _decaleOverlay(),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> rdv) {
    final id = parseIdOrThrow(rdv['id']);
    final statut = rdv['statut']?.toString() ?? '';
    final busy = _busyId == id;
    final closed = statut == 'ANNULE' || statut == 'TERMINE';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_statusIcon(statut), color: _statusColor(statut)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rdv['patient']?.toString() ?? 'Patient', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(rdv['date_heure']?.toString() ?? ''),
                      Text('${rdv['medecin'] ?? ''} — ${rdv['motif'] ?? ''}', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                Chip(label: Text(statut), visualDensity: VisualDensity.compact),
              ],
            ),
            if (!closed) ...[
              const Divider(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (statut != 'CONFIRME')
                    _btn('Confirmer', Colors.green, busy, () => _action(id, 'confirmer')),
                  if (statut != 'DEMANDE')
                    _btn('En attente', Colors.amber, busy, () => _action(id, 'attente')),
                  _btn('Décaler', Colors.blue, busy, () {
                    setState(() {
                      _decaleTarget = rdv;
                      _nouvelleDate = DateTime.now().add(const Duration(days: 1));
                    });
                  }),
                  if (statut == 'CONFIRME')
                    _btn('Terminer', Colors.grey, busy, () => _action(id, 'terminer')),
                  _btn('Annuler', Colors.red, busy, () => _action(id, 'annuler')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _btn(String label, Color color, bool busy, VoidCallback onTap) {
    return FilledButton.tonal(
      onPressed: busy ? null : onTap,
      style: FilledButton.styleFrom(foregroundColor: color),
      child: Text(label),
    );
  }

  Widget _decaleOverlay() {
    final rdv = _decaleTarget!;
    return Positioned.fill(
      child: Material(
        color: Colors.black54,
        child: Center(
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Reporter le rendez-vous', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text('${rdv['patient']} — ${rdv['medecin']}', style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  ListTile(
                    title: const Text('Nouvelle date et heure'),
                    subtitle: Text(_nouvelleDate.toString().substring(0, 16)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _nouvelleDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d == null || !mounted) return;
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(_nouvelleDate),
                      );
                      if (t == null || !mounted) return;
                      setState(() {
                        _nouvelleDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => setState(() => _decaleTarget = null), child: const Text('Annuler')),
                      FilledButton(onPressed: _submitDecale, child: const Text('Confirmer')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _statusIcon(String? statut) {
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

  Color _statusColor(String? statut) {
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
