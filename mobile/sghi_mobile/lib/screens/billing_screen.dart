import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import 'payement_screen.dart';
import 'pdf_viewer_screen.dart';

/// Facturation — parité `Billing.vue` (patient + staff CRUD).
class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final _api = ApiService();

  static const _billingStaffRoles = {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN'};
  static const _cashRoles = {'ADMIN', 'SUPER_ADMIN', 'COMPTABLE'};

  List<Map<String, dynamic>> _factures = [];
  List<Map<String, dynamic>> _commandesAFacturer = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _assurances = [];
  List<Map<String, dynamic>> _journal = [];
  Map<String, dynamic> _stats = {};

  bool _loading = true;
  bool _isPatient = true;
  bool _canManage = false;
  bool _canCash = false;
  bool _showJournal = false;
  String? _error;

  int? _newFacturePatientId;
  final _dateEcheance = TextEditingController();
  final _ligneDesc = TextEditingController();
  String _ligneType = 'CONSULTATION';
  final _lignePrix = TextEditingController(text: '0');

  int? _affilPatientId;
  int? _affilAssuranceId;
  final _affilNumero = TextEditingController();

  final _assuranceNom = TextEditingController();
  final _assuranceCode = TextEditingController();
  final _assuranceTaux = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _dateEcheance.dispose();
    _ligneDesc.dispose();
    _lignePrix.dispose();
    _affilNumero.dispose();
    _assuranceNom.dispose();
    _assuranceCode.dispose();
    _assuranceTaux.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final role = await AuthService.getRole();
    _isPatient = await AuthService.isPatient();
    _canManage = role != null && _billingStaffRoles.contains(role);
    _canCash = role != null && _cashRoles.contains(role);
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _factures = await _api.getFactures();
      if (_canManage) {
        final r = await Future.wait([
          _api.getFacturesStats(),
          _api.getCommandesPharmacieAFacturer(),
          _api.getPatients(pageSize: 200),
          _api.getAssurances(),
        ]);
        _stats = r[0] as Map<String, dynamic>;
        _commandesAFacturer = r[1] as List<Map<String, dynamic>>;
        _patients = r[2] as List<Map<String, dynamic>>;
        _assurances = r[3] as List<Map<String, dynamic>>;
      }
      if (_showJournal && _canManage) {
        _journal = await _api.getJournalComptable();
      }
    } catch (_) {
      _error = 'Impossible de charger les factures.';
    }
    if (mounted) setState(() => _loading = false);
  }

  String _fcfa(num? v) => '${(v ?? 0).toStringAsFixed(0)} FCFA';

  Future<void> _createFacture() async {
    if (_newFacturePatientId == null || _dateEcheance.text.isEmpty) return;
    try {
      final facture = await _api.createFacture({
        'patient_id': _newFacturePatientId,
        'date_echeance': _dateEcheance.text,
        'notes': '',
      });
      final fid = parseId(facture['id']);
      if (fid != null && _ligneDesc.text.trim().isNotEmpty) {
        await _api.addLigneFacture({
          'facture_id': fid,
          'type_ligne': _ligneType,
          'description': _ligneDesc.text.trim(),
          'quantite': 1,
          'prix_unitaire': double.tryParse(_lignePrix.text) ?? 0,
        });
      }
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Facture créée')));
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Création impossible')));
      }
    }
  }

  Future<void> _facturerCommande(int id) async {
    try {
      await _api.facturerCommandePharmacie(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Facture émise')));
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Facturation impossible')));
      }
    }
  }

  Future<void> _createAssurance() async {
    try {
      await _api.createAssurance({
        'nom': _assuranceNom.text.trim(),
        'code': _assuranceCode.text.trim(),
        'taux_reduction': int.tryParse(_assuranceTaux.text) ?? 0,
      });
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Assurance enregistrée')));
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enregistrement impossible')));
      }
    }
  }

  Future<void> _affilierPatient() async {
    if (_affilPatientId == null || _affilAssuranceId == null || _affilNumero.text.trim().isEmpty) return;
    try {
      await _api.createPatientAssurance({
        'patient_id': _affilPatientId,
        'assurance_id': _affilAssuranceId,
        'numero_affiliation': _affilNumero.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Patient affilié')));
      _affilNumero.clear();
      setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Affiliation impossible')));
      }
    }
  }

  Future<void> _exportCsv() async {
    final url = Uri.parse(_api.getExportPaiementsUrl());
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _openCreateModal() {
    _newFacturePatientId = null;
    _dateEcheance.text = DateTime.now().add(const Duration(days: 30)).toIso8601String().split('T').first;
    _ligneDesc.clear();
    _lignePrix.text = '0';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Nouvelle facture', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Patient', border: OutlineInputBorder()),
              items: _patients
                  .map((p) => DropdownMenuItem(value: parseId(p['id']), child: Text('${p['nom']} ${p['prenom']}')))
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => _newFacturePatientId = v,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _dateEcheance,
              decoration: const InputDecoration(labelText: 'Date échéance', border: OutlineInputBorder()),
              readOnly: true,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDate: DateTime.now().add(const Duration(days: 30)),
                );
                if (d != null) _dateEcheance.text = d.toIso8601String().split('T').first;
              },
            ),
            const SizedBox(height: 8),
            TextField(controller: _ligneDesc, decoration: const InputDecoration(labelText: 'Description ligne', border: OutlineInputBorder())),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: 'Type ligne', border: OutlineInputBorder()),
              initialValue: _ligneType,
              items: const [
                DropdownMenuItem(value: 'CONSULTATION', child: Text('Consultation')),
                DropdownMenuItem(value: 'EXAMEN_LABO', child: Text('Examen labo')),
                DropdownMenuItem(value: 'MEDICAMENT', child: Text('Médicament')),
                DropdownMenuItem(value: 'ACTE', child: Text('Acte médical')),
              ],
              onChanged: (v) => _ligneType = v ?? 'CONSULTATION',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _lignePrix,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Montant FCFA', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _createFacture, child: const Text('Créer')),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: _isPatient && !_canManage ? 'Mes factures' : 'Facturation',
      variant: _canManage || _canCash ? 'staff' : 'patient',
      actions: [
        if (_canManage)
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'create':
                  _openCreateModal();
                  break;
                case 'journal':
                  setState(() => _showJournal = !_showJournal);
                  _load();
                  break;
                case 'export':
                  _exportCsv();
                  break;
                case 'assurance':
                  _showAssuranceDialog();
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'create', child: Text('Facture manuelle')),
              PopupMenuItem(value: 'journal', child: Text('Journal comptable')),
              PopupMenuItem(value: 'export', child: Text('Export CSV paiements')),
              PopupMenuItem(value: 'assurance', child: Text('Nouvelle assurance')),
            ],
          ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(
                      children: [
                        const SizedBox(height: 120),
                        Center(child: Text(_error!)),
                        Center(child: TextButton(onPressed: _load, child: const Text('Réessayer'))),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        if (_canManage) ...[
                          _statsRow(),
                          if (_commandesAFacturer.isNotEmpty) _commandesSection(),
                          _assurancesSection(),
                          if (_showJournal) _journalSection(),
                        ],
                        if (_factures.isEmpty)
                          const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('Aucune facture')))
                        else
                          ..._factures.map(_factureTile),
                      ],
                    ),
            ),
    );
  }

  Widget _statsRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _statChip('Total', '${_stats['total_factures'] ?? _factures.length}'),
          _statChip('En attente', '${_stats['en_attente'] ?? 0}', Colors.amber),
          _statChip('Payées', '${_stats['payees'] ?? 0}', Colors.green),
          _statChip('CA', _fcfa(_stats['ca'] as num?), Colors.indigo),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, [Color? color]) {
    return Chip(
      avatar: CircleAvatar(backgroundColor: color ?? Colors.grey, radius: 10),
      label: Text('$label: $value'),
    );
  }

  Widget _commandesSection() {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Commandes pharmacie à facturer', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ..._commandesAFacturer.map((c) {
              final id = parseIdOrThrow(c['id']);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Commande #$id — ${c['patient']}'),
                subtitle: Text(_fcfa(c['montant_total'] as num?)),
                trailing: FilledButton(
                  onPressed: () => _facturerCommande(id),
                  child: const Text('Facturer'),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _assurancesSection() {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Assurances & tiers-payant', style: TextStyle(fontWeight: FontWeight.bold)),
            if (_assurances.isEmpty)
              const Text('Aucune assurance', style: TextStyle(color: Colors.grey))
            else
              ..._assurances.map(
                (a) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(a['nom']?.toString() ?? ''),
                  subtitle: Text('Code ${a['code']} · −${a['taux_reduction']}%'),
                ),
              ),
            const Divider(),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Patient', border: OutlineInputBorder(), isDense: true),
              items: _patients
                  .map((p) => DropdownMenuItem(value: parseId(p['id']), child: Text('${p['nom']} ${p['prenom']}')))
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _affilPatientId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Assurance', border: OutlineInputBorder(), isDense: true),
              items: _assurances
                  .map((a) => DropdownMenuItem(value: parseId(a['id']), child: Text(a['nom']?.toString() ?? '')))
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _affilAssuranceId = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _affilNumero,
              decoration: const InputDecoration(labelText: 'N° affiliation', border: OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: _affilierPatient, child: const Text('Affilier patient')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _journalSection() {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Journal comptable', style: TextStyle(fontWeight: FontWeight.bold)),
            if (_journal.isEmpty)
              const Text('Journal vide')
            else
              ..._journal.map(
                (j) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(j['type_operation']?.toString() ?? ''),
                  subtitle: Text('${j['date_operation'] ?? ''} · ${j['reference'] ?? ''}'),
                  trailing: Text(_fcfa(j['montant'] as num?)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _factureTile(Map<String, dynamic> f) {
    final reste = (f['montant_restant'] as num?)?.toDouble() ?? 0;
    final id = parseIdOrThrow(f['id']);
    final canDownload = f['telechargement_autorise'] == true;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(f['numero_facture']?.toString() ?? ''),
        subtitle: Text(
          _isPatient && !_canManage
              ? '${f['statut']} · ${_fcfa(f['montant_apres_reduction'] as num?)}'
              : '${f['patient']} · ${f['statut']} · reste ${_fcfa(reste)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.picture_as_pdf, color: canDownload ? Colors.red : Colors.grey),
              onPressed: canDownload
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PdfViewerScreen(
                            title: 'Facture ${f['numero_facture']}',
                            urlPath: _api.getFacturePdfPath(id),
                          ),
                        ),
                      )
                  : null,
            ),
            if (reste > 0 && _isPatient && !_canCash)
              TextButton(
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => PaymentScreen(factureId: id)));
                  _load();
                },
                child: const Text('Payer'),
              ),
          ],
        ),
      ),
    );
  }

  void _showAssuranceDialog() {
    _assuranceNom.clear();
    _assuranceCode.clear();
    _assuranceTaux.text = '10';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle assurance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _assuranceNom, decoration: const InputDecoration(labelText: 'Nom')),
            TextField(controller: _assuranceCode, decoration: const InputDecoration(labelText: 'Code')),
            TextField(
              controller: _assuranceTaux,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Taux réduction %'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _createAssurance();
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}
