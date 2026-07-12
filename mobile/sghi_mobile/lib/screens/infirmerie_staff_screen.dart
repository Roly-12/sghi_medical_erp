import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/vitals_chart.dart';

/// Infirmerie — aligné sur `Infirmerie.vue`.
class InfirmerieStaffScreen extends StatefulWidget {
  const InfirmerieStaffScreen({super.key});

  @override
  State<InfirmerieStaffScreen> createState() => _InfirmerieStaffScreenState();
}

class _InfirmerieStaffScreenState extends State<InfirmerieStaffScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _alertes = [];
  List<Map<String, dynamic>> _hospitalisations = [];
  List<Map<String, dynamic>> _historique = [];
  Map<String, dynamic> _tendances = {};
  bool _loading = true;
  int? _patientConst;
  int? _patientPlan;
  int? _patientHist;
  int? _hospPlan;

  final _taSys = TextEditingController();
  final _taDia = TextEditingController();
  final _fc = TextEditingController();
  final _temp = TextEditingController();
  final _spo2 = TextEditingController();
  final _poids = TextEditingController();
  final _planLibelle = TextEditingController();
  final _planFreq = TextEditingController(text: '8');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _taSys.dispose();
    _taDia.dispose();
    _fc.dispose();
    _temp.dispose();
    _spo2.dispose();
    _poids.dispose();
    _planLibelle.dispose();
    _planFreq.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.getPatients(pageSize: 200),
        _api.getAlertesDosesOmises(),
        _api.getActiveHospitalisations(),
      ]);
      _patients = r[0];
      _alertes = r[1];
      _hospitalisations = r[2];
    } catch (_) {
      _patients = [];
      _alertes = [];
      _hospitalisations = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _hospForPatient(int? pid) {
    if (pid == null) return [];
    return _hospitalisations.where((h) => parseId(h['patient_id']) == pid && h['statut'] == 'ACTIVE').toList();
  }

  List<DropdownMenuItem<int>> _patientDropdownItems() {
    final seen = <int>{};
    final items = <DropdownMenuItem<int>>[];
    for (final p in _patients) {
      final id = parseId(p['id']);
      if (id == null || !seen.add(id)) continue;
      items.add(DropdownMenuItem(
        value: id,
        child: Text('${p['nom']} ${p['prenom']}'),
      ));
    }
    return items;
  }

  List<DropdownMenuItem<int>> _hospDropdownItems(int? patientId) {
    final seen = <int>{};
    final items = <DropdownMenuItem<int>>[];
    for (final h in _hospForPatient(patientId)) {
      final id = parseId(h['id']);
      if (id == null || !seen.add(id)) continue;
      items.add(DropdownMenuItem(
        value: id,
        child: Text('Hosp. #$id — ${h['statut']}'),
      ));
    }
    return items;
  }

  Future<void> _submitConstantes() async {
    if (_patientConst == null) return;
    try {
      await _api.saisirConstantes({
        'patient_id': _patientConst,
        if (_taSys.text.isNotEmpty) 'tension_systolique': int.tryParse(_taSys.text),
        if (_taDia.text.isNotEmpty) 'tension_diastolique': int.tryParse(_taDia.text),
        if (_fc.text.isNotEmpty) 'frequence_cardiaque': int.tryParse(_fc.text),
        if (_temp.text.isNotEmpty) 'temperature': double.tryParse(_temp.text),
        if (_spo2.text.isNotEmpty) 'spo2': int.tryParse(_spo2.text),
        if (_poids.text.isNotEmpty) 'poids': double.tryParse(_poids.text),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Constantes enregistrées')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Erreur enregistrement')));
      }
    }
  }

  Future<void> _submitPlan() async {
    if (_patientPlan == null || _hospPlan == null || _planLibelle.text.trim().isEmpty) return;
    try {
      await _api.creerPlanSoin({
        'patient_id': _patientPlan,
        'hospitalisation_id': _hospPlan,
        'libelle': _planLibelle.text.trim(),
        'frequence_heures': int.tryParse(_planFreq.text) ?? 8,
      });
      _planLibelle.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan de soin créé')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Erreur plan de soin')));
      }
    }
  }

  Future<void> _loadHistorique(int? pid) async {
    if (pid == null) {
      setState(() {
        _historique = [];
        _tendances = {};
      });
      return;
    }
    try {
      final r = await Future.wait([
        _api.getConstantesPatient(pid),
        _api.getTendancesConstantes(pid),
      ]);
      _historique = r[0] as List<Map<String, dynamic>>;
      _tendances = r[1] as Map<String, dynamic>;
    } catch (_) {
      _historique = [];
      _tendances = {};
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Infirmerie',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_alertes.isNotEmpty)
                    Card(
                      color: Colors.amber.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Doses omises (${_alertes.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ..._alertes.map((a) => Text('${a['patient']} — ${a['libelle'] ?? a['message'] ?? ''}', style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                      ),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Constantes vitales', style: TextStyle(fontWeight: FontWeight.bold)),
                          DropdownButtonFormField<int>(
                            key: ValueKey('inf_const_$_patientConst'),
                            initialValue: _patientConst,
                            decoration: const InputDecoration(labelText: 'Patient'),
                            items: _patientDropdownItems(),
                            onChanged: (v) => setState(() => _patientConst = v),
                          ),
                          Row(children: [
                            Expanded(child: TextField(controller: _taSys, decoration: const InputDecoration(labelText: 'TA sys'), keyboardType: TextInputType.number)),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: _taDia, decoration: const InputDecoration(labelText: 'TA dia'), keyboardType: TextInputType.number)),
                          ]),
                          Row(children: [
                            Expanded(child: TextField(controller: _fc, decoration: const InputDecoration(labelText: 'FC'), keyboardType: TextInputType.number)),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: _temp, decoration: const InputDecoration(labelText: 'Temp °C'), keyboardType: TextInputType.number)),
                          ]),
                          Row(children: [
                            Expanded(child: TextField(controller: _spo2, decoration: const InputDecoration(labelText: 'SpO2 %'), keyboardType: TextInputType.number)),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: _poids, decoration: const InputDecoration(labelText: 'Poids kg'), keyboardType: TextInputType.number)),
                          ]),
                          FilledButton(onPressed: _submitConstantes, child: const Text('Enregistrer')),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Plan de soin', style: TextStyle(fontWeight: FontWeight.bold)),
                          DropdownButtonFormField<int>(
                            key: ValueKey('inf_plan_p_$_patientPlan'),
                            initialValue: _patientPlan,
                            decoration: const InputDecoration(labelText: 'Patient'),
                            items: _patientDropdownItems(),
                            onChanged: (v) => setState(() {
                              _patientPlan = v;
                              final hosp = _hospForPatient(v);
                              _hospPlan = hosp.isNotEmpty ? parseId(hosp.first['id']) : null;
                            }),
                          ),
                          DropdownButtonFormField<int>(
                            key: ValueKey('inf_plan_h_${_patientPlan}_$_hospPlan'),
                            initialValue: _hospPlan,
                            decoration: const InputDecoration(labelText: 'Hospitalisation'),
                            items: _hospDropdownItems(_patientPlan),
                            onChanged: (v) => setState(() => _hospPlan = v),
                          ),
                          TextField(controller: _planLibelle, decoration: const InputDecoration(labelText: 'Médicament / soin')),
                          TextField(controller: _planFreq, decoration: const InputDecoration(labelText: 'Fréquence (heures)'), keyboardType: TextInputType.number),
                          FilledButton(onPressed: _submitPlan, child: const Text('Créer le plan')),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Historique constantes', style: TextStyle(fontWeight: FontWeight.bold)),
                          DropdownButtonFormField<int>(
                            key: ValueKey('inf_hist_$_patientHist'),
                            initialValue: _patientHist,
                            decoration: const InputDecoration(labelText: 'Patient'),
                            items: _patientDropdownItems(),
                            onChanged: (v) {
                              setState(() => _patientHist = v);
                              _loadHistorique(v);
                            },
                          ),
                          if ((_tendances['labels'] as List?)?.isNotEmpty == true) ...[
                            const SizedBox(height: 12),
                            const Text('Graphiques tendances', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            VitalsChart(
                              key: const ValueKey('inf_chart_fc'),
                              title: 'FC (bpm)',
                              labels: (_tendances['labels'] as List).map((e) => e.toString()).toList(),
                              values: (_tendances['fc'] as List?)?.cast<num?>() ?? [],
                            ),
                            const SizedBox(height: 8),
                            VitalsChart(
                              key: const ValueKey('inf_chart_ta'),
                              title: 'TA systolique',
                              labels: (_tendances['labels'] as List).map((e) => e.toString()).toList(),
                              values: (_tendances['ta_sys'] as List?)?.cast<num?>() ?? [],
                            ),
                            const SizedBox(height: 8),
                            VitalsChart(
                              key: const ValueKey('inf_chart_temp'),
                              title: 'Température °C',
                              labels: (_tendances['labels'] as List).map((e) => e.toString()).toList(),
                              values: (_tendances['temp'] as List?)?.cast<num?>() ?? [],
                            ),
                            const SizedBox(height: 8),
                            VitalsChart(
                              key: const ValueKey('inf_chart_spo2'),
                              title: 'SpO2 %',
                              labels: (_tendances['labels'] as List).map((e) => e.toString()).toList(),
                              values: (_tendances['spo2'] as List?)?.cast<num?>() ?? [],
                            ),
                          ],
                          ..._historique.asMap().entries.map((e) => Padding(
                                key: ValueKey('inf_hist_row_${e.key}_${e.value['date']}'),
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  '${e.value['date'] ?? ''} — TA ${e.value['ta'] ?? ''} FC ${e.value['fc'] ?? ''} Temp ${e.value['temp'] ?? ''} SpO2 ${e.value['spo2'] ?? ''}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
