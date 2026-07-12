import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

class PrescriptionsScreen extends StatefulWidget {
  const PrescriptionsScreen({super.key});

  @override
  State<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends State<PrescriptionsScreen> {
  final _api = ApiService();

  List<Map<String, dynamic>> _prescriptions = [];
  List<Map<String, dynamic>> _hospis = [];
  List<Map<String, dynamic>> _medecins = [];

  bool _loading = true;
  bool _showForm = false;
  bool _saving = false;
  String _selectedFilter = 'Tous';
  int? _filterPatientId;
  bool _argsLoaded = false;

  int? _formHospiId;
  int? _formMedecinId;
  final _instructions = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsLoaded) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _filterPatientId = parseId(args['patient_id']);
      _argsLoaded = true;
      _loadPrescriptions();
    }
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadPrescriptions(), _loadFormData()]);
  }

  Future<void> _loadFormData() async {
    try {
      final r = await Future.wait([
        _api.getActiveHospitalisations(),
        _api.getDoctors(),
      ]);
      if (mounted) {
        setState(() {
          _hospis = r[0];
          _medecins = r[1];
        });
      }
    } catch (_) {}
  }

  Future<void> _loadPrescriptions() async {
    setState(() => _loading = true);
    try {
      var list = await _api.getStaffPrescriptions(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      if (_filterPatientId != null) {
        list = list.where((p) {
          final pid = parseId(p['patient_id'] ?? p['patient']?['id']);
          return pid == _filterPatientId;
        }).toList();
      }
      if (mounted) setState(() => _prescriptions = list);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de charger les ordonnances')),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_formHospiId == null || _formMedecinId == null || _instructions.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hospitalisation, médecin et instructions requis')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.createPrescription({
        'hospitalisation_id': _formHospiId,
        'medecin_id': _formMedecinId,
        'instructions': _instructions.text.trim(),
        'lignes': [],
      });
      if (!mounted) return;
      setState(() {
        _showForm = false;
        _formHospiId = null;
        _formMedecinId = null;
        _instructions.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prescription créée')),
      );
      await _loadPrescriptions();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de créer la prescription')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _validate(Map<String, dynamic> p) async {
    try {
      await _api.validatePrescription(parseIdOrThrow(p['id']));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ordonnance validée')),
      );
      _loadPrescriptions();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Validation impossible')),
        );
      }
    }
  }

  Future<void> _sign(Map<String, dynamic> p) async {
    try {
      await _api.signerPrescription(parseIdOrThrow(p['id']));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ordonnance signée')),
      );
      _loadPrescriptions();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signature impossible')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Ordonnances',
      variant: 'staff',
      actions: [
        IconButton(
          icon: Icon(_showForm ? Icons.close : Icons.add),
          onPressed: () => setState(() => _showForm = !_showForm),
        ),
      ],
      body: Column(
        children: [
          if (_showForm) _buildForm(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', 'BROUILLON', 'VALIDEE', 'SIGNEE', 'ANNULEE'].map((filter) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(filter),
                      selected: _selectedFilter == filter,
                      onSelected: (_) {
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
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadPrescriptions,
                    child: _prescriptions.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Aucune ordonnance')),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _prescriptions.length,
                            itemBuilder: (_, i) => _card(_prescriptions[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Nouvelle ordonnance', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Hospitalisation active', border: OutlineInputBorder()),
              initialValue: _formHospiId,
              items: _hospis
                  .map(
                    (h) => DropdownMenuItem(
                      value: parseId(h['id']),
                      child: Text('${h['patient']} — ${h['lit'] ?? ''}', overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _formHospiId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Médecin', border: OutlineInputBorder()),
              initialValue: _formMedecinId,
              items: _medecins
                  .map(
                    (m) => DropdownMenuItem(
                      value: parseId(m['id']),
                      child: Text('Dr ${m['nom'] ?? ''}'),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _formMedecinId = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _instructions,
              decoration: const InputDecoration(labelText: 'Instructions *', border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Enregistrement…' : 'Prescrire'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> p) {
    final statut = p['statut']?.toString() ?? '';
    final verrouillee = p['verrouillee'] == true;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Text(p['patient']?.toString() ?? 'Patient'),
        subtitle: Text('${p['medecin'] ?? '—'} · $statut${verrouillee ? ' 🔒' : ''}'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p['instructions'] != null) Text('Instructions: ${p['instructions']}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if (statut == 'BROUILLON')
                      FilledButton(
                        onPressed: () => _validate(p),
                        child: const Text('Valider'),
                      ),
                    if (statut == 'VALIDEE' && !verrouillee)
                      FilledButton(
                        onPressed: () => _sign(p),
                        child: const Text('Signer'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
