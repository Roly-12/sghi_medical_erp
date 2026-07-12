import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Hospitalisations — parité `Hospitalisations.vue` (admission, transfert, sortie, facturation).
class HospitalisationsScreen extends StatefulWidget {
  const HospitalisationsScreen({super.key});

  @override
  State<HospitalisationsScreen> createState() => _HospitalisationsScreenState();
}

class _HospitalisationsScreenState extends State<HospitalisationsScreen> {
  final _api = ApiService();

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _beds = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _services = [];

  bool _loading = true;
  bool _showForm = false;
  bool _saving = false;
  String? _error;

  int? _patientId;
  int? _litId;
  int? _medecinId;
  final _motif = TextEditingController(text: 'Consultation');
  final _dateSortie = TextEditingController();

  Map<String, dynamic>? _transferTarget;
  int? _transferLitId;
  int? _transferServiceId;
  final _transferMotif = TextEditingController(text: 'Transfert interne');

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _motif.dispose();
    _dateSortie.dispose();
    _transferMotif.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([
        _api.getHospitalisations(),
        _api.getPatients(pageSize: 200),
        _api.getAvailableBeds(),
        _api.getDoctors(),
        _api.getServices(),
      ]);
      _items = r[0];
      _patients = r[1];
      _beds = r[2];
      _doctors = r[3];
      _services = r[4];
    } catch (_) {
      _error = 'Impossible de charger les hospitalisations.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refreshBeds() async {
    try {
      _beds = await _api.getAvailableBeds();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _submitAdmission() async {
    if (_patientId == null || _litId == null || _medecinId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Patient, lit et médecin requis')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.createHospitalisation({
        'patient_id': _patientId,
        'lit_id': _litId,
        'medecin_id': _medecinId,
        'motif': _motif.text.trim(),
        if (_dateSortie.text.isNotEmpty) 'date_sortie_prevue': _dateSortie.text,
      });
      if (!mounted) return;
      setState(() {
        _showForm = false;
        _patientId = null;
        _litId = null;
        _medecinId = null;
        _motif.text = 'Consultation';
        _dateSortie.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Patient hospitalisé')),
      );
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Admission impossible')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _discharge(Map<String, dynamic> h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la sortie'),
        content: const Text('Le lit sera libéré automatiquement.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sortie')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.sortieHospitalisation(parseIdOrThrow(h['id']));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sortie enregistrée')),
      );
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sortie impossible')),
        );
      }
    }
  }

  Future<void> _openTransfer(Map<String, dynamic> h) async {
    await _refreshBeds();
    if (!mounted) return;
    setState(() {
      _transferTarget = h;
      _transferLitId = null;
      _transferServiceId = null;
      _transferMotif.text = 'Transfert interne';
    });
  }

  Future<void> _submitTransfer() async {
    if (_transferTarget == null || _transferLitId == null || _transferServiceId == null) return;
    try {
      await _api.transferHospitalisation(parseIdOrThrow(_transferTarget!['id']), {
        'lit_destination_id': _transferLitId,
        'service_destination_id': _transferServiceId,
        'motif': _transferMotif.text.trim(),
      });
      if (!mounted) return;
      setState(() => _transferTarget = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transfert effectué')),
      );
      await _loadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transfert impossible')),
        );
      }
    }
  }

  Future<void> _facturer(int id) async {
    try {
      final res = await _api.facturerHospitalisation(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message']?.toString() ?? 'Facture générée')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Facturation impossible')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Hospitalisations',
      variant: 'staff',
      actions: [
        IconButton(
          icon: Icon(_showForm ? Icons.close : Icons.add),
          tooltip: 'Nouvelle admission',
          onPressed: () => setState(() => _showForm = !_showForm),
        ),
      ],
      body: Stack(
        children: [
          Column(
            children: [
              if (_showForm) _buildForm(),
              Expanded(child: _buildList()),
            ],
          ),
          if (_transferTarget != null) _buildTransferOverlay(),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _error != null
          ? ListView(
              children: [
                const SizedBox(height: 80),
                Center(child: Text(_error!)),
                Center(child: TextButton(onPressed: _loadAll, child: const Text('Réessayer'))),
              ],
            )
          : _items.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('Aucune hospitalisation')),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _items.length,
                  itemBuilder: (_, i) => _card(_items[i]),
                ),
    );
  }

  Widget _buildForm() {
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Nouvelle admission', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Patient', border: OutlineInputBorder()),
              initialValue: _patientId,
              items: _patients
                  .map((p) => DropdownMenuItem(value: parseId(p['id']), child: Text('${p['nom']} ${p['prenom']}')))
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _patientId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Lit disponible', border: OutlineInputBorder()),
              initialValue: _litId,
              items: _beds
                  .map(
                    (l) => DropdownMenuItem(
                      value: parseId(l['id']),
                      child: Text('Lit ${l['numero']} — ${l['service'] ?? ''}'),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _litId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Médecin référent', border: OutlineInputBorder()),
              initialValue: _medecinId,
              items: _doctors
                  .map(
                    (m) => DropdownMenuItem(
                      value: parseId(m['id']),
                      child: Text('Dr ${m['nom']} ${m['prenom'] ?? ''}'),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _medecinId = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _motif,
              decoration: const InputDecoration(labelText: 'Motif', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _dateSortie,
              decoration: const InputDecoration(labelText: 'Date sortie prévue', border: OutlineInputBorder()),
              readOnly: true,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDate: DateTime.now(),
                );
                if (d != null) {
                  setState(() => _dateSortie.text = d.toIso8601String().split('T').first);
                }
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submitAdmission,
              child: Text(_saving ? 'Enregistrement…' : 'Hospitaliser'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> h) {
    final active = h['statut']?.toString() == 'ACTIVE';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(h['patient']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 4),
            Text('Lit ${h['lit'] ?? '—'} · Dr ${h['medecin'] ?? '—'}'),
            const SizedBox(height: 4),
            Chip(
              label: Text(h['statut']?.toString() ?? ''),
              backgroundColor: active ? Colors.green.shade100 : Colors.grey.shade200,
              visualDensity: VisualDensity.compact,
            ),
            if (active) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(onPressed: () => _discharge(h), child: const Text('Sortie', style: TextStyle(color: Colors.red))),
                  TextButton(onPressed: () => _openTransfer(h), child: const Text('Transfert')),
                  TextButton(
                    onPressed: () => _facturer(parseIdOrThrow(h['id'])),
                    child: const Text('Facturer', style: TextStyle(color: Colors.green)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransferOverlay() {
    final h = _transferTarget!;
    return Positioned.fill(
      child: Material(
        color: Colors.black54,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Transfert — ${h['patient']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      decoration: const InputDecoration(labelText: 'Lit destination', border: OutlineInputBorder()),
                      initialValue: _transferLitId,
                      items: _beds
                          .map(
                            (l) => DropdownMenuItem(
                              value: parseId(l['id']),
                              child: Text('Lit ${l['numero']}'),
                            ),
                          )
                          .where((i) => i.value != null)
                          .toList(),
                      onChanged: (v) => setState(() => _transferLitId = v),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      decoration: const InputDecoration(labelText: 'Service destination', border: OutlineInputBorder()),
                      initialValue: _transferServiceId,
                      items: _services
                          .map(
                            (s) => DropdownMenuItem(
                              value: parseId(s['id']),
                              child: Text(s['nom']?.toString() ?? ''),
                            ),
                          )
                          .where((i) => i.value != null)
                          .toList(),
                      onChanged: (v) => setState(() => _transferServiceId = v),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _transferMotif,
                      decoration: const InputDecoration(labelText: 'Motif transfert', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => setState(() => _transferTarget = null),
                          child: const Text('Annuler'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(onPressed: _submitTransfer, child: const Text('Transférer')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
