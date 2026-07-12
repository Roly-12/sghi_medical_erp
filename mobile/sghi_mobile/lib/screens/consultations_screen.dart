import 'dart:async';

import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

class ConsultationsScreen extends StatefulWidget {
  const ConsultationsScreen({super.key});

  @override
  State<ConsultationsScreen> createState() => _ConsultationsScreenState();
}

class _ConsultationsScreenState extends State<ConsultationsScreen> {
  final _api = ApiService();

  List<Map<String, dynamic>> _consultations = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _medecins = [];
  List<Map<String, dynamic>> _cimResults = [];

  bool _loading = true;
  bool _showForm = false;
  bool _saving = false;
  String _selectedFilter = 'Tous';
  int? _filterPatientId;
  int? _contextRdvId;
  bool _argsLoaded = false;

  int? _formPatientId;
  int? _formMedecinId;
  int? _formCim10Id;
  final _cimQuery = TextEditingController();
  final _motif = TextEditingController();
  final _notes = TextEditingController();
  Timer? _cimTimer;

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
      _contextRdvId = parseId(args['rdv_id']);
      _argsLoaded = true;
      _loadConsultations();
    }
  }

  @override
  void dispose() {
    _cimTimer?.cancel();
    _cimQuery.dispose();
    _motif.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadConsultations(), _loadFormData()]);
  }

  Future<void> _loadFormData() async {
    try {
      final r = await Future.wait([
        _api.getPatients(pageSize: 200),
        _api.getDoctors(),
      ]);
      if (mounted) {
        setState(() {
          _patients = r[0];
          _medecins = r[1];
        });
      }
    } catch (_) {}
  }

  Future<void> _loadConsultations() async {
    setState(() => _loading = true);
    try {
      var list = await _api.getStaffConsultations(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      if (_filterPatientId != null) {
        list = list.where((c) {
          final pid = parseId(c['patient_id'] ?? c['patient']?['id']);
          return pid == _filterPatientId;
        }).toList();
      }
      if (mounted) setState(() => _consultations = list);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de charger les consultations')),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  void _searchCim(String q) {
    _cimTimer?.cancel();
    _cimTimer = Timer(const Duration(milliseconds: 300), () async {
      if (q.trim().length < 2) {
        if (mounted) setState(() => _cimResults = []);
        return;
      }
      try {
        final results = await _api.searchCIM10(q);
        if (mounted) setState(() => _cimResults = results);
      } catch (_) {
        if (mounted) setState(() => _cimResults = []);
      }
    });
  }

  Future<void> _submit() async {
    if (_formPatientId == null || _formMedecinId == null || _motif.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Patient, médecin et motif sont obligatoires')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.createConsultation({
        'patient_id': _formPatientId,
        'medecin_id': _formMedecinId,
        if (_formCim10Id != null) 'cim10_id': _formCim10Id,
        'motif': _motif.text.trim(),
        'notes': _notes.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _showForm = false;
        _formPatientId = null;
        _formMedecinId = null;
        _formCim10Id = null;
        _cimQuery.clear();
        _motif.clear();
        _notes.clear();
        _cimResults = [];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Consultation enregistrée')),
      );
      await _loadConsultations();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'enregistrer la consultation')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _closeConsultation(Map<String, dynamic> c) async {
    try {
      await _api.closeConsultation(parseIdOrThrow(c['id']));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Consultation clôturée')),
      );
      _loadConsultations();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur lors de la clôture')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Consultations',
      variant: 'staff',
      actions: [
        IconButton(
          icon: Icon(_showForm ? Icons.close : Icons.add),
          tooltip: _showForm ? 'Fermer' : 'Nouvelle consultation',
          onPressed: () => setState(() => _showForm = !_showForm),
        ),
      ],
      body: Column(
        children: [
          if (_contextRdvId != null)
            MaterialBanner(
              content: Text('Contexte RDV #$_contextRdvId — patient #${_filterPatientId ?? '—'}'),
              leading: const Icon(Icons.event),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.medecinAgenda,
                    arguments: {'rdv_id': _contextRdvId},
                  ),
                  child: const Text('Voir agenda'),
                ),
              ],
            ),
          if (_showForm) _buildForm(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', 'EN_COURS', 'CLOTUREE', 'ANNULEE'].map((filter) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(filter),
                      selected: _selectedFilter == filter,
                      onSelected: (_) {
                        setState(() => _selectedFilter = filter);
                        _loadConsultations();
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
                    onRefresh: _loadConsultations,
                    child: _consultations.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Aucune consultation')),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _consultations.length,
                            itemBuilder: (_, i) => _card(_consultations[i]),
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
            const Text('Nouvelle consultation', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Patient', border: OutlineInputBorder()),
              initialValue: _formPatientId,
              items: _patients
                  .map(
                    (p) => DropdownMenuItem(
                      value: parseId(p['id']),
                      child: Text('${p['nom'] ?? ''} ${p['prenom'] ?? ''}'.trim()),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _formPatientId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(labelText: 'Médecin', border: OutlineInputBorder()),
              initialValue: _formMedecinId,
              items: _medecins
                  .map(
                    (m) => DropdownMenuItem(
                      value: parseId(m['id']),
                      child: Text('Dr ${m['nom'] ?? ''} ${m['prenom'] ?? ''}'.trim()),
                    ),
                  )
                  .where((i) => i.value != null)
                  .toList(),
              onChanged: (v) => setState(() => _formMedecinId = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cimQuery,
              decoration: const InputDecoration(
                labelText: 'Recherche CIM-10',
                border: OutlineInputBorder(),
                hintText: 'Min. 2 caractères',
              ),
              onChanged: _searchCim,
            ),
            if (_cimResults.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(labelText: 'Diagnostic CIM-10', border: OutlineInputBorder()),
                initialValue: _formCim10Id,
                items: _cimResults
                    .map(
                      (c) => DropdownMenuItem(
                        value: parseId(c['id']),
                        child: Text('${c['code']} — ${c['libelle']}', overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .where((i) => i.value != null)
                    .toList(),
                onChanged: (v) => setState(() => _formCim10Id = v),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _motif,
              decoration: const InputDecoration(labelText: 'Motif *', border: OutlineInputBorder()),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes cliniques', border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> c) {
    final statut = c['statut']?.toString() ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Icon(_statusIcon(statut), color: _statusColor(statut)),
        title: Text(c['patient']?.toString() ?? 'Patient inconnu'),
        subtitle: Text('${c['medecin'] ?? '—'} · CIM: ${c['cim10_code'] ?? '—'}'),
        trailing: Chip(
          label: Text(statut),
          backgroundColor: _statusColor(statut).withValues(alpha: 0.12),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c['motif'] != null) Text('Motif: ${c['motif']}'),
                if (c['notes'] != null) ...[
                  const SizedBox(height: 6),
                  Text('Notes: ${c['notes']}'),
                ],
                if (statut != 'CLOTUREE' && statut != 'ANNULEE') ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _closeConsultation(c),
                    icon: const Icon(Icons.check),
                    label: const Text('Clôturer'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _statusIcon(String statut) {
    switch (statut) {
      case 'EN_COURS':
        return Icons.medical_services;
      case 'CLOTUREE':
        return Icons.check_circle;
      case 'ANNULEE':
        return Icons.cancel;
      default:
        return Icons.event;
    }
  }

  Color _statusColor(String statut) {
    switch (statut) {
      case 'EN_COURS':
        return Colors.blue;
      case 'CLOTUREE':
        return Colors.green;
      case 'ANNULEE':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
