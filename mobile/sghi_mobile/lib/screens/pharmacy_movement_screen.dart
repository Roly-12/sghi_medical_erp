import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Mouvements stock — aligné sur `PharmacyMovement.vue`.
class PharmacyMovementScreen extends StatefulWidget {
  const PharmacyMovementScreen({super.key});

  @override
  State<PharmacyMovementScreen> createState() => _PharmacyMovementScreenState();
}

class _PharmacyMovementScreenState extends State<PharmacyMovementScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _movements = [];
  bool _loading = true;
  int? _produitId;
  String _type = 'ENTREE';
  final _quantite = TextEditingController(text: '1');
  final _motif = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _quantite.dispose();
    _motif.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.getPharmacyProducts(page: 1, pageSize: 100),
        _api.getPharmacyMovements(),
      ]);
      _products = r[0];
      _movements = r[1];
    } catch (_) {
      _products = [];
      _movements = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_produitId == null || _motif.text.trim().isEmpty) return;
    try {
      await _api.createPharmacyMovement({
        'produit_id': _produitId,
        'type_mouvement': _type,
        'quantite': int.tryParse(_quantite.text) ?? 1,
        'motif': _motif.text.trim(),
      });
      _motif.clear();
      _quantite.text = '1';
      _produitId = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mouvement enregistré')));
      }
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d\'enregistrer')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Mouvement de stock',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Nouveau mouvement', style: TextStyle(fontWeight: FontWeight.bold)),
                          DropdownButtonFormField<int>(
                            key: ValueKey('pharma_mv_prod_$_produitId'),
                            initialValue: _produitId,
                            decoration: const InputDecoration(labelText: 'Produit'),
                            items: _products
                                .map((p) => DropdownMenuItem(
                                      value: parseId(p['id']),
                                      child: Text('${p['nom']} (stock ${p['quantite_stock']})'),
                                    ))
                                .toList(),
                            onChanged: (v) => setState(() => _produitId = v),
                          ),
                          DropdownButtonFormField<String>(
                            key: ValueKey('pharma_mv_type_$_type'),
                            initialValue: _type,
                            decoration: const InputDecoration(labelText: 'Type'),
                            items: const [
                              DropdownMenuItem(value: 'ENTREE', child: Text('Entrée')),
                              DropdownMenuItem(value: 'SORTIE', child: Text('Sortie')),
                            ],
                            onChanged: (v) => setState(() => _type = v ?? 'ENTREE'),
                          ),
                          TextField(controller: _quantite, decoration: const InputDecoration(labelText: 'Quantité'), keyboardType: TextInputType.number),
                          TextField(controller: _motif, decoration: const InputDecoration(labelText: 'Motif'), maxLines: 2),
                          const SizedBox(height: 8),
                          FilledButton(onPressed: _submit, child: const Text('Enregistrer')),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Derniers mouvements', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_movements.isEmpty)
                    const Text('Aucun mouvement')
                  else
                    ..._movements.take(30).map((m) => Card(
                          child: ListTile(
                            title: Text(m['produit']?.toString() ?? m['produit_nom']?.toString() ?? 'Produit'),
                            subtitle: Text('${m['type_mouvement'] ?? m['type']} · Qté ${m['quantite']}\n${m['motif'] ?? ''}'),
                            isThreeLine: true,
                          ),
                        )),
                ],
              ),
            ),
    );
  }
}
