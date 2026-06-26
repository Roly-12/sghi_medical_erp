import 'package:flutter/material.dart';
import '../../services/api_service.dart';

class StaffAgendaScreen extends StatefulWidget {
  const StaffAgendaScreen({super.key});
  @override
  State<StaffAgendaScreen> createState() => _StaffAgendaScreenState();
}

class _StaffAgendaScreenState extends State<StaffAgendaScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _rdvs = [];
  bool _loading = true;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _rdvs = await _api.getStaffRendezVous();
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _action(int id, String action) async {
    try {
      await _api.staffRdvAction(id, action);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('RDV $action')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agenda staff'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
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
                        onSelected: (a) => _action(r['id'] as int, a),
                        itemBuilder: (_) => [
                          if (statut == 'DEMANDE') const PopupMenuItem(value: 'confirmer', child: Text('Confirmer')),
                          if (statut != 'ANNULE') const PopupMenuItem(value: 'annuler', child: Text('Annuler')),
                          if (statut == 'CONFIRME') const PopupMenuItem(value: 'terminer', child: Text('Terminer')),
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

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _commandes = await _api.getStaffCommandesPharma();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Commandes pharmacie'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: _commandes.length,
                itemBuilder: (_, i) {
                  final c = _commandes[i];
                  final id = c['id'] as int;
                  final statut = c['statut']?.toString() ?? '';
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: ListTile(
                      title: Text(c['patient']?.toString() ?? 'Patient'),
                      subtitle: Text('${c['montant_total']} FCFA — $statut'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (statut == 'DEMANDE')
                            IconButton(
                              icon: const Icon(Icons.check, color: Colors.green),
                              onPressed: () async {
                                await _api.staffConfirmerCommande(id);
                                _load();
                              },
                            ),
                          if (statut == 'CONFIRME' && c['facture_id'] == null)
                            IconButton(
                              icon: const Icon(Icons.receipt, color: Colors.blue),
                              onPressed: () async {
                                await _api.staffFacturerCommande(id);
                                _load();
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await _api.getConsultations();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consultations'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final c = _items[i];
                return ListTile(
                  title: Text(c['patient']?.toString() ?? ''),
                  subtitle: Text('${c['medecin']} — ${c['statut'] ?? ''}'),
                );
              },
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await _api.getPrescriptionsStaff();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Prescriptions'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final p = _items[i];
                return ListTile(
                  title: Text(p['patient']?.toString() ?? ''),
                  subtitle: Text('${p['medecin']} — ${p['statut']}'),
                  trailing: Text(p['instructions']?.toString().substring(0, 20) ?? ''),
                );
              },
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _medecins = await _api.getMedecinsStaff();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Médecins'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _data = await _api.getReportsSummary();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Rapports'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: ListView(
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _notifs = await _api.getNotificationsStaff();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alertes'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _logs = await _api.getAuditLogs();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Journal d\'audit'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _p = await _api.getParametresSite();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres site'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(title: const Text('Établissement'), subtitle: Text(_p['nom_site']?.toString() ?? '')),
          ListTile(title: const Text('Ville'), subtitle: Text(_p['ville']?.toString() ?? '')),
          ListTile(title: const Text('Téléphone'), subtitle: Text(_p['telephone']?.toString() ?? '')),
          ListTile(title: const Text('Email'), subtitle: Text(_p['email']?.toString() ?? '')),
        ],
      ),
    );
  }
}

class SecretariatHubScreen extends StatelessWidget {
  const SecretariatHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Secrétariat'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.calendar_month),
            title: const Text('Agenda rendez-vous'),
            onTap: () => Navigator.pushNamed(context, '/staff-agenda'),
          ),
          ListTile(
            leading: const Icon(Icons.people),
            title: const Text('Patients'),
            onTap: () => Navigator.pushNamed(context, '/patients'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt),
            title: const Text('Facturation'),
            onTap: () => Navigator.pushNamed(context, '/billing'),
          ),
          ListTile(
            leading: const Icon(Icons.chat),
            title: const Text('Messages'),
            onTap: () => Navigator.pushNamed(context, '/messages'),
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scanner QR'),
            onTap: () => Navigator.pushNamed(context, '/scan-qr'),
          ),
        ],
      ),
    );
  }
}
