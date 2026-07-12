import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import 'pdf_viewer_screen.dart';

/// Laboratoire staff — parité `Laboratory.vue` (examens, types, création, workflow, PDF).
class LaboratoryScreen extends StatefulWidget {
  const LaboratoryScreen({super.key});

  @override
  State<LaboratoryScreen> createState() => _LaboratoryScreenState();
}

class _LaboratoryScreenState extends State<LaboratoryScreen> with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late final TabController _tabs;

  List<Map<String, dynamic>> _examens = [];
  List<Map<String, dynamic>> _types = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _medecins = [];
  List<Map<String, dynamic>> _enCours = [];

  bool _loading = true;

  // Nouveau type
  final _typeNom = TextEditingController();
  final _typeCode = TextEditingController();
  final _typePrix = TextEditingController(text: '0');
  final _typeDelai = TextEditingController(text: '24');

  // Nouvel examen
  int? _exPatientId;
  int? _exTypeId;
  int? _exMedecinId;

  // Saisie résultat
  int? _selectedExamenId;
  final _resultat = TextEditingController();
  final _commentaire = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _typeNom.dispose();
    _typeCode.dispose();
    _typePrix.dispose();
    _typeDelai.dispose();
    _resultat.dispose();
    _commentaire.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.getExamens(),
        _api.getExamTypes(),
        _api.getPatients(pageSize: 200),
        _api.getDoctors(),
        _api.getExamensEnAttente(),
      ]);
      _examens = r[0];
      _types = r[1];
      _patients = r[2];
      _medecins = r[3];
      _enCours = r[4];
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _createType() async {
    try {
      await _api.createExamType({
        'nom': _typeNom.text.trim(),
        'code': _typeCode.text.trim(),
        'prix': int.tryParse(_typePrix.text) ?? 0,
        'delai_resultat_heures': int.tryParse(_typeDelai.text) ?? 24,
      });
      _typeNom.clear();
      _typeCode.clear();
      _typePrix.text = '0';
      _typeDelai.text = '24';
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type enregistré')));
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enregistrement impossible')));
      }
    }
  }

  Future<void> _createExamen() async {
    if (_exPatientId == null || _exTypeId == null || _exMedecinId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Patient, type et médecin requis')),
      );
      return;
    }
    try {
      await _api.createExamen({
        'patient_id': _exPatientId,
        'type_examen_id': _exTypeId,
        'medecin_id': _exMedecinId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Examen créé')));
      _tabs.animateTo(0);
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Création impossible')));
      }
    }
  }

  Future<void> _action(int id, String action) async {
    try {
      switch (action) {
        case 'prelevement':
          await _api.addPrelevement(id);
          break;
        case 'affecter':
          await _api.affecterExamen(id);
          break;
        case 'valider':
          await _api.validerExamenBiologiste(id);
          break;
        case 'publier':
          await _api.publierExamen(id);
          break;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action $action effectuée')));
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action $action impossible')),
        );
      }
    }
  }

  Future<void> _saveResultat() async {
    if (_selectedExamenId == null || _resultat.text.trim().isEmpty) return;
    try {
      await _api.saisirResultatExamen(
        _selectedExamenId!,
        resultat: _resultat.text.trim(),
        commentaire: _commentaire.text.trim(),
      );
      if (!mounted) return;
      _resultat.clear();
      _commentaire.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Résultat enregistré')));
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saisie impossible')));
      }
    }
  }

  void _openPdf(int id, String label) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          title: 'Examen $label',
          urlPath: _api.getExamenPdfPath(id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Laboratoire',
      variant: 'staff',
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabs: const [
              Tab(text: 'Examens'),
              Tab(text: 'Types'),
              Tab(text: 'Nouveau'),
              Tab(text: 'Résultats'),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabs,
                    children: [
                      _examensTab(),
                      _typesTab(),
                      _nouveauTab(),
                      _resultatsTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _examensTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _examens.isEmpty
          ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Aucun examen'))])
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _examens.length,
              itemBuilder: (_, i) {
                final e = _examens[i];
                final id = parseIdOrThrow(e['id']);
                final statut = e['statut']?.toString() ?? '';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e['patient']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${e['type_examen'] ?? ''} · $statut'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (statut == 'PRESCRIT')
                              _actionChip('Prélèvement', () => _action(id, 'prelevement')),
                            if (statut == 'PRESCRIT' || statut == 'EN_COURS')
                              _actionChip('Affecter', () => _action(id, 'affecter')),
                            if (statut == 'ANALYSE' || statut == 'EN_COURS')
                              _actionChip('Valider bio', () => _action(id, 'valider')),
                            if (statut == 'VALIDE')
                              _actionChip('Publier', () => _action(id, 'publier')),
                            _actionChip('PDF', () => _openPdf(id, '#$id')),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _actionChip(String label, VoidCallback onTap) {
    return ActionChip(label: Text(label), onPressed: onTap);
  }

  Widget _typesTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Ajouter un type d\'examen', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(controller: _typeNom, decoration: const InputDecoration(labelText: 'Nom', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: _typeCode, decoration: const InputDecoration(labelText: 'Code', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(
            controller: _typePrix,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Prix FCFA', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _typeDelai,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Délai (heures)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _createType, child: const Text('Enregistrer le type')),
          const SizedBox(height: 24),
          Text('Types enregistrés (${_types.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._types.map(
            (t) => ListTile(
              title: Text(t['nom']?.toString() ?? ''),
              subtitle: Text('${t['code']} · ${t['prix']} FCFA · ${t['delai_resultat_heures'] ?? 24}h'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nouveauTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Patient', border: OutlineInputBorder()),
          initialValue: _exPatientId,
          items: _patients
              .map((p) => DropdownMenuItem(value: parseId(p['id']), child: Text('${p['nom']} ${p['prenom']}')))
              .where((i) => i.value != null)
              .toList(),
          onChanged: (v) => setState(() => _exPatientId = v),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Type d\'examen', border: OutlineInputBorder()),
          initialValue: _exTypeId,
          items: _types
              .map(
                (t) => DropdownMenuItem(
                  value: parseId(t['id']),
                  child: Text('${t['nom']} — ${t['prix']} FCFA'),
                ),
              )
              .where((i) => i.value != null)
              .toList(),
          onChanged: (v) => setState(() => _exTypeId = v),
        ),
        if (_types.isEmpty)
          TextButton(onPressed: () => _tabs.animateTo(1), child: const Text('Créer un type d\'abord')),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Médecin prescripteur', border: OutlineInputBorder()),
          initialValue: _exMedecinId,
          items: _medecins
              .map(
                (m) => DropdownMenuItem(
                  value: parseId(m['id']),
                  child: Text('Dr ${m['nom']} ${m['prenom'] ?? ''}'),
                ),
              )
              .where((i) => i.value != null)
              .toList(),
          onChanged: (v) => setState(() => _exMedecinId = v),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _createExamen, child: const Text('Créer l\'examen')),
      ],
    );
  }

  Widget _resultatsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Examen en cours', border: OutlineInputBorder()),
          initialValue: _selectedExamenId,
          items: _enCours
              .map(
                (e) => DropdownMenuItem(
                  value: parseId(e['id']),
                  child: Text('${e['patient']} — ${e['type_examen']}', overflow: TextOverflow.ellipsis),
                ),
              )
              .where((i) => i.value != null)
              .toList(),
          onChanged: (v) => setState(() => _selectedExamenId = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _resultat,
          decoration: const InputDecoration(labelText: 'Résultat', border: OutlineInputBorder()),
          maxLines: 5,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _commentaire,
          decoration: const InputDecoration(labelText: 'Commentaire', border: OutlineInputBorder()),
          maxLines: 2,
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _saveResultat, child: const Text('Enregistrer le résultat')),
      ],
    );
  }
}
