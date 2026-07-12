import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Validation biologiste — parité `BiologisteValidation.vue`.
class BiologisteValidationScreen extends StatefulWidget {
  const BiologisteValidationScreen({super.key});

  @override
  State<BiologisteValidationScreen> createState() => _BiologisteValidationScreenState();
}

class _BiologisteValidationScreenState extends State<BiologisteValidationScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _examens = [];
  bool _loading = true;
  int? _busyId;

  int get _urgents => _examens.where((e) => e['urgent'] == true).length;

  int get _tauxValidation {
    if (_examens.isEmpty) return 0;
    final v = _examens.where((e) {
      final s = e['statut']?.toString() ?? '';
      return s == 'VALIDE' || s == 'PUBLIE';
    }).length;
    return ((v / _examens.length) * 100).round();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _examens = await _api.getExamensAValider();
    } catch (_) {
      _examens = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _valider(int id) async {
    setState(() => _busyId = id);
    try {
      await _api.validerExamenBiologiste(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Examen validé')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Validation impossible — le laborantin doit d\'abord saisir le résultat.'),
          ),
        );
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  Future<void> _publier(int id) async {
    setState(() => _busyId = id);
    try {
      await _api.publierExamen(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Résultat publié au patient')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Publication impossible')));
      }
    }
    if (mounted) setState(() => _busyId = null);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Validation biologiste',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _kpi('À valider', '${_examens.length}', Colors.purple),
                      _kpi('Taux validation', '$_tauxValidation%', Colors.green),
                      _kpi('Urgents', '$_urgents', Colors.red),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_examens.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(
                        child: Text(
                          'Aucun examen en attente — le laborantin doit d\'abord saisir les résultats (statut « En analyse »).',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ..._examens.map(_card),
                ],
              ),
            ),
    );
  }

  Widget _kpi(String label, String value, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> e) {
    final id = parseIdOrThrow(e['id']);
    final statut = e['statut']?.toString() ?? '';
    final busy = _busyId == id;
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e['patient']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(e['type_examen']?.toString() ?? ''),
                      Text(e['resultat_apercu']?.toString() ?? '—', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Chip(label: Text(statut), visualDensity: VisualDensity.compact),
                    if (e['urgent'] == true)
                      const Text('URGENT', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 11)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (statut == 'ANALYSE')
                  FilledButton(
                    onPressed: busy ? null : () => _valider(id),
                    child: Text(busy ? '…' : 'Valider'),
                  ),
                FilledButton.tonal(
                  onPressed: (busy || statut == 'ANALYSE') ? null : () => _publier(id),
                  child: Text(busy ? '…' : 'Publier'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
