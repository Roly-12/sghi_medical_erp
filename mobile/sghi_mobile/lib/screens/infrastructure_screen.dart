import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Infrastructure hospitalière — aligné sur `Infrastructure.vue`.
class InfrastructureScreen extends StatefulWidget {
  const InfrastructureScreen({super.key});

  @override
  State<InfrastructureScreen> createState() => _InfrastructureScreenState();
}

class _InfrastructureScreenState extends State<InfrastructureScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _batiments = [];
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _chambres = [];
  bool _loading = true;

  final _batimentNom = TextEditingController();
  final _serviceNom = TextEditingController();
  int? _serviceBatimentId;
  final _chambreNum = TextEditingController();
  int? _chambreServiceId;
  final _litNum = TextEditingController();
  int? _litChambreId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _batimentNom.dispose();
    _serviceNom.dispose();
    _chambreNum.dispose();
    _litNum.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.getBatiments(),
        _api.getServices(),
        _api.getChambres(),
      ]);
      _batiments = r[0];
      _services = r[1];
      _chambres = r[2];
    } catch (_) {
      _batiments = [];
      _services = [];
      _chambres = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addBatiment() async {
    if (_batimentNom.text.trim().isEmpty) return;
    await _api.createBatiment({'nom': _batimentNom.text.trim()});
    _batimentNom.clear();
    await _load();
  }

  Future<void> _addService() async {
    if (_serviceNom.text.trim().isEmpty || _serviceBatimentId == null) return;
    await _api.createService({'nom': _serviceNom.text.trim(), 'batiment_id': _serviceBatimentId});
    _serviceNom.clear();
    _serviceBatimentId = null;
    await _load();
  }

  Future<void> _addChambre() async {
    if (_chambreNum.text.trim().isEmpty || _chambreServiceId == null) return;
    await _api.createChambre({
      'numero': _chambreNum.text.trim(),
      'service_id': _chambreServiceId,
      'capacite': 2,
    });
    _chambreNum.clear();
    _chambreServiceId = null;
    await _load();
  }

  Future<void> _addLit() async {
    if (_litNum.text.trim().isEmpty || _litChambreId == null) return;
    await _api.createLit({'numero': _litNum.text.trim(), 'chambre_id': _litChambreId});
    _litNum.clear();
    _litChambreId = null;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lit ajouté')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Infrastructure',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _section(
                    'Bâtiments',
                    form: Row(
                      children: [
                        Expanded(child: TextField(controller: _batimentNom, decoration: const InputDecoration(hintText: 'Nom'))),
                        IconButton.filled(onPressed: _addBatiment, icon: const Icon(Icons.add)),
                      ],
                    ),
                    items: _batiments.map((b) => '• ${b['nom']}').toList(),
                  ),
                  _section(
                    'Services',
                    form: Column(
                      children: [
                        TextField(controller: _serviceNom, decoration: const InputDecoration(hintText: 'Nom service')),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int>(
                          key: ValueKey('infra_bat_$_serviceBatimentId'),
                          initialValue: _serviceBatimentId,
                          decoration: const InputDecoration(hintText: 'Bâtiment'),
                          items: _batiments
                              .map((b) => DropdownMenuItem(value: parseId(b['id']), child: Text(b['nom']?.toString() ?? '')))
                              .toList(),
                          onChanged: (v) => setState(() => _serviceBatimentId = v),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(onPressed: _addService, child: const Text('Ajouter service')),
                      ],
                    ),
                    items: _services.map((s) => '• ${s['nom']} (${s['batiment'] ?? ''})').toList(),
                  ),
                  _section(
                    'Chambres & Lits',
                    form: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(controller: _chambreNum, decoration: const InputDecoration(hintText: 'N° chambre')),
                        DropdownButtonFormField<int>(
                          key: ValueKey('infra_chambre_svc_$_chambreServiceId'),
                          initialValue: _chambreServiceId,
                          decoration: const InputDecoration(hintText: 'Service'),
                          items: _services
                              .map((s) => DropdownMenuItem(value: parseId(s['id']), child: Text(s['nom']?.toString() ?? '')))
                              .toList(),
                          onChanged: (v) => setState(() => _chambreServiceId = v),
                        ),
                        FilledButton(onPressed: _addChambre, child: const Text('Ajouter chambre')),
                        const Divider(height: 24),
                        TextField(controller: _litNum, decoration: const InputDecoration(hintText: 'N° lit')),
                        DropdownButtonFormField<int>(
                          key: ValueKey('infra_lit_ch_$_litChambreId'),
                          initialValue: _litChambreId,
                          decoration: const InputDecoration(hintText: 'Chambre'),
                          items: _chambres
                              .map((c) => DropdownMenuItem(
                                    value: parseId(c['id']),
                                    child: Text('${c['numero']} — ${c['service'] ?? ''}'),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _litChambreId = v),
                        ),
                        FilledButton(onPressed: _addLit, child: const Text('Ajouter lit')),
                      ],
                    ),
                    items: _chambres.map((c) => 'Ch. ${c['numero']} — ${c['service'] ?? ''}').toList(),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _section(String title, {required Widget form, required List<String> items}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            form,
            const SizedBox(height: 12),
            if (items.isEmpty)
              Text('Aucun élément', style: TextStyle(color: Colors.grey.shade600, fontSize: 13))
            else
              ...items.map((t) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(t, style: const TextStyle(fontSize: 13)))),
          ],
        ),
      ),
    );
  }
}
