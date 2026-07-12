import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/password_field.dart';

/// Annuaire médecins staff — aligné sur `Doctors.vue`.
class DoctorsStaffScreen extends StatefulWidget {
  const DoctorsStaffScreen({super.key});

  @override
  State<DoctorsStaffScreen> createState() => _DoctorsStaffScreenState();
}

class _DoctorsStaffScreenState extends State<DoctorsStaffScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _medecins = [];
  bool _loading = true;
  bool _showForm = false;
  String _search = '';

  final _nom = TextEditingController();
  final _prenom = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _specialite = TextEditingController();
  final _telephone = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nom.dispose();
    _prenom.dispose();
    _email.dispose();
    _password.dispose();
    _specialite.dispose();
    _telephone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _medecins = await _api.getMedecinsStaff();
    } catch (_) {
      _medecins = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _medecins;
    final q = _search.toLowerCase();
    return _medecins.where((m) {
      final blob = '${m['nom']} ${m['prenom']} ${m['specialite']} ${m['email']}'.toLowerCase();
      return blob.contains(q);
    }).toList();
  }

  Future<void> _create() async {
    try {
      await _api.createDoctorAccount({
        'nom': _nom.text.trim(),
        'prenom': _prenom.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text,
        'specialite': _specialite.text.trim(),
        'telephone': _telephone.text.trim(),
      });
      _nom.clear();
      _prenom.clear();
      _email.clear();
      _password.clear();
      _specialite.clear();
      _telephone.clear();
      setState(() => _showForm = false);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Médecin créé')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de créer le médecin')));
      }
    }
  }

  Future<void> _toggleActif(Map<String, dynamic> m) async {
    final id = parseIdOrThrow(m['id']);
    final actif = m['est_actif'] == true;
    await _api.updateDoctor(id, {'est_actif': !actif});
    await _load();
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce médecin ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await _api.deleteDoctor(id);
    await _load();
  }

  Future<void> _edit(Map<String, dynamic> m) async {
    final nom = TextEditingController(text: m['nom']?.toString() ?? '');
    final prenom = TextEditingController(text: m['prenom']?.toString() ?? '');
    final email = TextEditingController(text: m['email']?.toString() ?? '');
    final spec = TextEditingController(text: m['specialite']?.toString() ?? '');
    final tel = TextEditingController(text: m['telephone']?.toString() ?? '');
    final ordre = TextEditingController(text: m['numero_ordre']?.toString() ?? '');
    var actif = m['est_actif'] == true;
    var visible = m['visible_portail'] != false;

    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Modifier médecin'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nom, decoration: const InputDecoration(labelText: 'Nom')),
                TextField(controller: prenom, decoration: const InputDecoration(labelText: 'Prénom')),
                TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
                TextField(controller: spec, decoration: const InputDecoration(labelText: 'Spécialité')),
                TextField(controller: tel, decoration: const InputDecoration(labelText: 'Téléphone')),
                TextField(controller: ordre, decoration: const InputDecoration(labelText: 'N° ordre')),
                SwitchListTile(
                  title: const Text('Actif'),
                  value: actif,
                  onChanged: (v) => setDlg(() => actif = v),
                ),
                SwitchListTile(
                  title: const Text('Visible portail'),
                  value: visible,
                  onChanged: (v) => setDlg(() => visible = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (saved == true) {
      await _api.updateDoctor(parseIdOrThrow(m['id']), {
        'nom': nom.text.trim(),
        'prenom': prenom.text.trim(),
        'email': email.text.trim(),
        'specialite': spec.text.trim(),
        'telephone': tel.text.trim(),
        'numero_ordre': ordre.text.trim(),
        'est_actif': actif,
        'visible_portail': visible,
      });
      await _load();
    }
    nom.dispose();
    prenom.dispose();
    email.dispose();
    spec.dispose();
    tel.dispose();
    ordre.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Médecins',
      variant: 'staff',
      actions: [
        IconButton(
          icon: Icon(_showForm ? Icons.close : Icons.person_add),
          onPressed: () => setState(() => _showForm = !_showForm),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Rechercher un médecin…',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                  if (_showForm) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom *')),
                            TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom *')),
                            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email *')),
                            PasswordField(controller: _password, labelText: 'Mot de passe *'),
                            TextField(controller: _specialite, decoration: const InputDecoration(labelText: 'Spécialité *')),
                            TextField(controller: _telephone, decoration: const InputDecoration(labelText: 'Téléphone *')),
                            const SizedBox(height: 12),
                            FilledButton(onPressed: _create, child: const Text('Créer le médecin')),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_filtered.isEmpty)
                    const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Aucun médecin')))
                  else
                    ..._filtered.map((m) {
                      final id = parseIdOrThrow(m['id']);
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr ${m['nom']} ${m['prenom']}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              Text(m['specialite']?.toString() ?? '', style: TextStyle(color: Colors.grey.shade600)),
                              Text(m['email']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                              Text(
                                m['est_actif'] == true ? 'Actif' : 'Inactif',
                                style: TextStyle(
                                  color: m['est_actif'] == true ? Colors.green : Colors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(onPressed: () => _edit(m), child: const Text('Modifier')),
                                  TextButton(onPressed: () => _toggleActif(m), child: Text(m['est_actif'] == true ? 'Désactiver' : 'Activer')),
                                  TextButton(onPressed: () => _delete(id), child: const Text('Supprimer', style: TextStyle(color: Colors.red))),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
