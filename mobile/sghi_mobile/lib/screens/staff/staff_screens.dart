import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/sse_service.dart';
import '../../utils/parse_id.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/sghi_app_bar.dart';
import '../../navigation/app_drawer.dart';

class StaffAgendaScreen extends StatefulWidget {
  const StaffAgendaScreen({super.key});
  @override
  State<StaffAgendaScreen> createState() => _StaffAgendaScreenState();
}

class _StaffAgendaScreenState extends State<StaffAgendaScreen> {
  final _api = ApiService();
  final _sse = SseService();
  List<Map<String, dynamic>> _rdvs = [];
  bool _loading = true;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _rdvs = await _api.getStaffRendezVous();
    } catch (_) {
      _error = 'Impossible de charger l\'agenda. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _action(int id, String action, [Map<String, dynamic>? rdv]) async {
    if (action == 'decaler' && rdv != null) {
      await _decalerRdv(id, rdv);
      return;
    }
    try {
      await _api.staffRdvAction(id, action);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('RDV $action')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Action impossible')));
    }
  }

  Future<void> _decalerRdv(int id, Map<String, dynamic> rdv) async {
    var nouvelle = DateTime.now().add(const Duration(days: 1));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Reporter — ${rdv['patient']}'),
          content: ListTile(
            title: const Text('Nouvelle date'),
            subtitle: Text(nouvelle.toString().substring(0, 16)),
            onTap: () async {
              final d = await showDatePicker(
                context: ctx,
                initialDate: nouvelle,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d == null || !ctx.mounted) return;
              final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(nouvelle));
              if (t == null || !ctx.mounted) return;
              setDlg(() => nouvelle = DateTime(d.year, d.month, d.day, t.hour, t.minute));
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _api.decalerRdv(id, nouvelle.toIso8601String());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('RDV reporté')));
        await _load();
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report impossible')));
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    // Temps réel : un nouveau RDV demandé par un patient (ou modifié) apparaît
    // sans que le personnel ait à tirer pour rafraîchir manuellement.
    _sse.connect();
    _sse.events.listen((event) {
      if (mounted && event.type == 'rdv') _load();
    });
  }

  @override
  void dispose() {
    _sse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Agenda staff'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(_error!, textAlign: TextAlign.center),
                            ),
                            const SizedBox(height: 12),
                            TextButton(onPressed: _load, child: const Text('Réessayer')),
                          ],
                        ),
                      ),
                    ])
                  : ListView.builder(
                itemCount: _rdvs.length,
                itemBuilder: (_, i) {
                  final r = _rdvs[i];
                  final statut = r['statut']?.toString() ?? '';
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: ListTile(
                      title: Text(r['patient']?.toString() ?? ''),
                      subtitle: Text('${r['medecin']} — ${r['date_heure']}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (a) => _action(parseIdOrThrow(r['id']), a, r),
                        itemBuilder: (_) => [
                        if (statut == 'DEMANDE') const PopupMenuItem(value: 'confirmer', child: Text('Confirmer')),
                          if (statut != 'ANNULE' && statut != 'TERMINE') ...[
                            if (statut != 'DEMANDE') const PopupMenuItem(value: 'attente', child: Text('En attente')),
                            const PopupMenuItem(value: 'decaler', child: Text('Décaler')),
                          ],
                          if (statut == 'CONFIRME') const PopupMenuItem(value: 'terminer', child: Text('Terminer')),
                          if (statut != 'ANNULE' && statut != 'TERMINE') const PopupMenuItem(value: 'annuler', child: Text('Annuler')),
                        ],
                      ),
                      isThreeLine: true,
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class StaffPharmacyScreen extends StatefulWidget {
  const StaffPharmacyScreen({super.key});
  @override
  State<StaffPharmacyScreen> createState() => _StaffPharmacyScreenState();
}

class _StaffPharmacyScreenState extends State<StaffPharmacyScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _commandes = [];
  bool _loading = true;
  String? _error;
  String _filterStatut = 'Tous';
  int? _busyId;
  Map<String, dynamic>? _annuleTarget;
  final _motifAnnulation = TextEditingController();

  @override
  void dispose() {
    _motifAnnulation.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _commandes = await _api.getStaffCommandesPharma(
        statut: _filterStatut == 'Tous' ? null : _filterStatut,
      );
    } catch (_) {
      _error = 'Impossible de charger les commandes.';
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filterStatut == 'Tous') return _commandes;
    return _commandes.where((c) => c['statut']?.toString() == _filterStatut).toList();
  }

  String _fcfa(dynamic v) => '${(v as num?)?.toStringAsFixed(0) ?? v ?? 0} FCFA';

  Future<void> _confirmer(int id) async {
    setState(() => _busyId = id);
    try {
      await _api.staffConfirmerCommande(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Commande confirmée')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Confirmation impossible')));
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  Future<void> _facturer(int id) async {
    setState(() => _busyId = id);
    try {
      await _api.staffFacturerCommande(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Facture émise')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Facturation impossible')));
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  Future<void> _submitAnnule() async {
    if (_annuleTarget == null || _motifAnnulation.text.trim().isEmpty) return;
    final id = parseIdOrThrow(_annuleTarget!['id']);
    setState(() => _busyId = id);
    try {
      await _api.staffAnnulerCommande(id, _motifAnnulation.text.trim());
      if (mounted) {
        setState(() => _annuleTarget = null);
        _motifAnnulation.clear();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Commande annulée')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Annulation impossible')));
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Commandes pharmacie',
      variant: 'staff',
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Tous', 'EN_ATTENTE', 'CONFIRME', 'FACTUREE', 'ANNULE'].map((f) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(f),
                          selected: _filterStatut == f,
                          onSelected: (_) {
                            setState(() => _filterStatut = f);
                            _load();
                          },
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
                        onRefresh: _load,
                        child: _error != null
                            ? ListView(
                                children: [
                                  const SizedBox(height: 80),
                                  Center(child: Text(_error!)),
                                  Center(child: TextButton(onPressed: _load, child: const Text('Réessayer'))),
                                ],
                              )
                            : _filtered.isEmpty
                                ? ListView(
                                    children: const [
                                      SizedBox(height: 120),
                                      Center(child: Text('Aucune commande pharmacie')),
                                    ],
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.all(12),
                                    itemCount: _filtered.length,
                                    itemBuilder: (_, i) => _card(_filtered[i]),
                                  ),
                      ),
              ),
            ],
          ),
          if (_annuleTarget != null) _annuleOverlay(),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> c) {
    final id = parseIdOrThrow(c['id']);
    final statut = c['statut']?.toString() ?? '';
    final busy = _busyId == id;
    final lignes = c['lignes'] is List ? c['lignes'] as List : [];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Commande #$id — ${c['patient'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Chip(label: Text(statut), visualDensity: VisualDensity.compact),
              ],
            ),
            Text(c['created_at']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (lignes.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...lignes.map(
                (l) => Text(
                  '• ${l['produit'] ?? ''} × ${l['quantite'] ?? 0} — ${_fcfa(l['sous_total'] ?? l['prix'])}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
            Text('Total : ${_fcfa(c['montant_total'])}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
            if (c['motif_annulation'] != null)
              Text('Motif : ${c['motif_annulation']}', style: TextStyle(color: Colors.red.shade700, fontSize: 12)),
            if (c['numero_facture'] != null)
              Text('Facture : ${c['numero_facture']}', style: const TextStyle(color: Colors.blue, fontSize: 12)),
            if (statut == 'EN_ATTENTE' || statut == 'DEMANDE') ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: busy ? null : () => _confirmer(id),
                    child: Text(busy ? '…' : 'Confirmer'),
                  ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () {
                            setState(() {
                              _annuleTarget = c;
                              _motifAnnulation.clear();
                            });
                          },
                    child: const Text('Annuler'),
                  ),
                ],
              ),
            ],
            if (statut == 'CONFIRME' && c['facture_id'] == null) ...[
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: busy ? null : () => _facturer(id),
                child: Text(busy ? '…' : 'Émettre la facture'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _annuleOverlay() {
    final c = _annuleTarget!;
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
                  Text('Annuler la commande #${c['id']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('${c['patient'] ?? ''}', style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _motifAnnulation,
                    decoration: const InputDecoration(
                      labelText: 'Explication pour le patient *',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 4,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => setState(() => _annuleTarget = null), child: const Text('Fermer')),
                      FilledButton(onPressed: _submitAnnule, child: const Text('Confirmer l\'annulation')),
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
}

class StaffConsultationsScreen extends StatefulWidget {
  const StaffConsultationsScreen({super.key});
  @override
  State<StaffConsultationsScreen> createState() => _StaffConsultationsScreenState();
}

class _StaffConsultationsScreenState extends State<StaffConsultationsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _items = await _api.getConsultations();
    } catch (_) {
      _error = 'Impossible de charger les consultations. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Consultations'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    const SizedBox(height: 80),
                    Center(
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(_error!, textAlign: TextAlign.center),
                          ),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _load, child: const Text('Réessayer')),
                        ],
                      ),
                    ),
                  ]),
                )
              : _items.isEmpty
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Aucune consultation enregistrée')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final c = _items[i];
                return ListTile(
                  title: Text(c['patient']?.toString() ?? c['patient_nom']?.toString() ?? 'Patient'),
                  subtitle: Text('${c['medecin'] ?? c['medecin_nom'] ?? ''} — ${c['statut'] ?? ''}'),
                );
              },
            ),
                ),
    );
  }
}

class StaffPrescriptionsScreen extends StatefulWidget {
  const StaffPrescriptionsScreen({super.key});
  @override
  State<StaffPrescriptionsScreen> createState() => _StaffPrescriptionsScreenState();
}

class _StaffPrescriptionsScreenState extends State<StaffPrescriptionsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _items = await _api.getPrescriptionsStaff();
    } catch (_) {
      _error = 'Impossible de charger les prescriptions. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Prescriptions'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    const SizedBox(height: 80),
                    Center(
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(_error!, textAlign: TextAlign.center),
                          ),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _load, child: const Text('Réessayer')),
                        ],
                      ),
                    ),
                  ]),
                )
              : _items.isEmpty
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Aucune prescription')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final p = _items[i];
                final instr = p['instructions']?.toString() ?? '';
                return ListTile(
                  title: Text(p['patient']?.toString() ?? p['patient_nom']?.toString() ?? 'Patient'),
                  subtitle: Text('${p['medecin'] ?? p['medecin_nom'] ?? ''} — ${p['statut'] ?? ''}'),
                  trailing: instr.length > 20 ? Text('${instr.substring(0, 20)}…') : Text(instr),
                );
              },
            ),
                ),
    );
  }
}

class StaffDoctorsScreen extends StatefulWidget {
  const StaffDoctorsScreen({super.key});
  @override
  State<StaffDoctorsScreen> createState() => _StaffDoctorsScreenState();
}

class _StaffDoctorsScreenState extends State<StaffDoctorsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _medecins = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _medecins = await _api.getMedecinsStaff();
    } catch (_) {
      _error = 'Impossible de charger la liste des médecins. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Médecins'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    const SizedBox(height: 80),
                    Center(
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(_error!, textAlign: TextAlign.center),
                          ),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _load, child: const Text('Réessayer')),
                        ],
                      ),
                    ),
                  ]),
                )
              : ListView.builder(
              itemCount: _medecins.length,
              itemBuilder: (_, i) {
                final m = _medecins[i];
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.medical_services)),
                  title: Text('Dr ${m['nom'] ?? ''} ${m['prenom'] ?? ''}'),
                  subtitle: Text(m['specialite']?.toString() ?? ''),
                );
              },
            ),
    );
  }
}

class StaffReportsScreen extends StatefulWidget {
  const StaffReportsScreen({super.key});
  @override
  State<StaffReportsScreen> createState() => _StaffReportsScreenState();
}

class _StaffReportsScreenState extends State<StaffReportsScreen> {
  final _api = ApiService();
  Map<String, dynamic> _data = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _data = await _api.getReportsSummary();
    } catch (_) {
      _error = 'Impossible de charger les rapports. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: SghiAppBar(title: 'Rapports'),
      drawer: const AppDrawer(variant: 'staff'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ListView(children: [
                const SizedBox(height: 80),
                Center(
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: const Text('Réessayer')),
                    ],
                  ),
                ),
              ])
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _kpi('Patients', _data['total_patients']),
                  _kpi('Hospitalisations actives', _data['hospitalisations_actives']),
                  _kpi('Lits occupés', _data['lits_occupes']),
                  _kpi('CA (FCFA)', _data['chiffre_affaires']),
                  _kpi('Factures en attente', _data['factures_en_attente']),
                  _kpi('Examens en cours', _data['examens_en_cours']),
                  _kpi('Produits critiques', _data['produits_critiques']),
                ],
              ),
      ),
    );
  }

  Widget _kpi(String label, dynamic v) => Card(
        child: ListTile(title: Text(label), trailing: Text('${v ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold))),
      );
}

class StaffNotificationsScreen extends StatefulWidget {
  const StaffNotificationsScreen({super.key});
  @override
  State<StaffNotificationsScreen> createState() => _StaffNotificationsScreenState();
}

class _StaffNotificationsScreenState extends State<StaffNotificationsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _notifs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _notifs = await _api.getNotificationsStaff();
    } catch (_) {
      _error = 'Impossible de charger les alertes. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Alertes'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(_error!, textAlign: TextAlign.center),
                            ),
                            const SizedBox(height: 12),
                            TextButton(onPressed: _load, child: const Text('Réessayer')),
                          ],
                        ),
                      ),
                    ])
                  : ListView.builder(
              itemCount: _notifs.length,
              itemBuilder: (_, i) {
                final n = _notifs[i];
                return ListTile(
                  leading: Icon(
                    n['type'] == 'error' ? Icons.error : Icons.info,
                    color: n['type'] == 'warning' ? Colors.orange : Colors.blue,
                  ),
                  title: Text(n['title']?.toString() ?? ''),
                  subtitle: Text(n['message']?.toString() ?? ''),
                );
              },
            ),
            ),
    );
  }
}

class StaffAuditScreen extends StatefulWidget {
  const StaffAuditScreen({super.key});
  @override
  State<StaffAuditScreen> createState() => _StaffAuditScreenState();
}

class _StaffAuditScreenState extends State<StaffAuditScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _logs = await _api.getAuditLogs();
    } catch (_) {
      _error = 'Impossible de charger le journal d\'audit. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: 'Journal d\'audit'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(_error!, textAlign: TextAlign.center),
                            ),
                            const SizedBox(height: 12),
                            TextButton(onPressed: _load, child: const Text('Réessayer')),
                          ],
                        ),
                      ),
                    ])
                  : ListView.builder(
              itemCount: _logs.length,
              itemBuilder: (_, i) {
                final l = _logs[i];
                return ListTile(
                  title: Text('${l['action']} — ${l['user']}'),
                  subtitle: Text('${l['method']} ${l['path']}'),
                );
              },
            ),
            ),
    );
  }
}

class StaffSettingsScreen extends StatefulWidget {
  const StaffSettingsScreen({super.key});
  @override
  State<StaffSettingsScreen> createState() => _StaffSettingsScreenState();
}

class _StaffSettingsScreenState extends State<StaffSettingsScreen> {
  final _api = ApiService();
  Map<String, dynamic> _p = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _p = await _api.getParametresSite();
    } catch (_) {
      _error = 'Impossible de charger les paramètres du site. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: SghiAppBar(title: 'Paramètres site'),
      drawer: const AppDrawer(variant: 'staff'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!)),
                    TextButton(onPressed: _load, child: const Text('Réessayer')),
                  ],
                ),
              ),
            ListTile(title: const Text('Établissement'), subtitle: Text(_p['nom_site']?.toString() ?? '')),
            ListTile(title: const Text('Ville'), subtitle: Text(_p['ville']?.toString() ?? '')),
            ListTile(title: const Text('Téléphone'), subtitle: Text(_p['telephone']?.toString() ?? '')),
            ListTile(title: const Text('Email'), subtitle: Text(_p['email']?.toString() ?? '')),
          ],
        ),
      ),
    );
  }
}