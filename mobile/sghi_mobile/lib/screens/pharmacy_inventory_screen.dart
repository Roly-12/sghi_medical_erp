import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Inventaire pharmacie — aligné sur `PharmacyInventory.vue`.
class PharmacyInventoryScreen extends StatefulWidget {
  const PharmacyInventoryScreen({super.key});

  @override
  State<PharmacyInventoryScreen> createState() => _PharmacyInventoryScreenState();
}

class _PharmacyInventoryScreenState extends State<PharmacyInventoryScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _products = [];
  Map<String, dynamic> _stats = {};
  bool _loading = true;
  bool _showForm = false;
  int? _editingId;

  final _code = TextEditingController();
  final _nom = TextEditingController();
  final _categorie = TextEditingController();
  final _unite = TextEditingController();
  final _stock = TextEditingController();
  final _seuil = TextEditingController();
  final _prixAchat = TextEditingController();
  final _prixVente = TextEditingController();
  final _lot = TextEditingController();
  final _fab = TextEditingController();
  final _perm = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _nom.dispose();
    _categorie.dispose();
    _unite.dispose();
    _stock.dispose();
    _seuil.dispose();
    _prixAchat.dispose();
    _prixVente.dispose();
    _lot.dispose();
    _fab.dispose();
    _perm.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.getPharmacyProducts(page: 1, pageSize: 100),
        _api.getPharmacyProductsStats(),
      ]);
      _products = r[0] as List<Map<String, dynamic>>;
      _stats = r[1] as Map<String, dynamic>;
    } catch (_) {
      _products = [];
      _stats = {};
    }
    if (mounted) setState(() => _loading = false);
  }

  void _openForm([Map<String, dynamic>? p]) {
    _editingId = p != null ? parseId(p['id']) : null;
    _code.text = p?['code']?.toString() ?? '';
    _nom.text = p?['nom']?.toString() ?? '';
    _categorie.text = p?['categorie']?.toString() ?? '';
    _unite.text = p?['unite']?.toString() ?? 'boîte';
    _stock.text = '${p?['quantite_stock'] ?? 0}';
    _seuil.text = '${p?['seuil_alerte'] ?? 5}';
    _prixAchat.text = '${p?['prix_achat'] ?? 0}';
    _prixVente.text = '${p?['prix_vente'] ?? 0}';
    _lot.text = p?['lot']?.toString() ?? '';
    _fab.text = p?['date_fabrication']?.toString().split('T').first ?? '';
    _perm.text = p?['date_peremption']?.toString().split('T').first ?? '';
    setState(() => _showForm = true);
  }

  void _closeForm() => setState(() {
        _showForm = false;
        _editingId = null;
      });

  Map<String, dynamic> _payload() => {
        'code': _code.text.trim(),
        'nom': _nom.text.trim(),
        'categorie': _categorie.text.trim(),
        'unite': _unite.text.trim(),
        'quantite_stock': int.tryParse(_stock.text) ?? 0,
        'seuil_alerte': int.tryParse(_seuil.text) ?? 5,
        'prix_achat': double.tryParse(_prixAchat.text) ?? 0,
        'prix_vente': double.tryParse(_prixVente.text) ?? 0,
        'lot': _lot.text.trim(),
        'date_fabrication': _fab.text.trim(),
        'date_peremption': _perm.text.trim(),
      };

  Future<void> _submit() async {
    try {
      if (_editingId != null) {
        await _api.updatePharmacyProduct(_editingId!, _payload());
      } else {
        await _api.createPharmacyProduct(_payload());
      }
      _closeForm();
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Erreur enregistrement produit')));
      }
    }
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce produit ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await _api.deletePharmacyProduct(id);
    await _load();
  }

  String _fcfa(dynamic v) => '${(double.tryParse(v?.toString() ?? '') ?? 0).toStringAsFixed(0)} FCFA';

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Inventaire pharmacie',
      variant: 'staff',
      actions: [
        IconButton(
          icon: Icon(_showForm ? Icons.close : Icons.add),
          onPressed: () => _showForm ? _closeForm() : _openForm(),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.8,
                    children: [
                      _stat('Total', '${_stats['total'] ?? _products.length}'),
                      _stat('Critiques', '${_stats['critiques'] ?? 0}', color: Colors.red),
                      _stat('Périmés', '${_stats['perimes'] ?? 0}', color: Colors.orange),
                      _stat('Valeur', _fcfa(_stats['valeur'])),
                    ],
                  ),
                  if (_showForm) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(_editingId != null ? 'Modifier produit' : 'Nouveau produit', style: const TextStyle(fontWeight: FontWeight.bold)),
                            TextField(controller: _code, decoration: const InputDecoration(labelText: 'Code')),
                            TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom')),
                            TextField(controller: _categorie, decoration: const InputDecoration(labelText: 'Catégorie')),
                            TextField(controller: _unite, decoration: const InputDecoration(labelText: 'Unité')),
                            TextField(controller: _stock, decoration: const InputDecoration(labelText: 'Stock'), keyboardType: TextInputType.number),
                            TextField(controller: _seuil, decoration: const InputDecoration(labelText: 'Seuil alerte'), keyboardType: TextInputType.number),
                            TextField(controller: _prixAchat, decoration: const InputDecoration(labelText: 'Prix achat'), keyboardType: TextInputType.number),
                            TextField(controller: _prixVente, decoration: const InputDecoration(labelText: 'Prix vente'), keyboardType: TextInputType.number),
                            TextField(controller: _lot, decoration: const InputDecoration(labelText: 'Lot')),
                            TextField(controller: _fab, decoration: const InputDecoration(labelText: 'Date fabrication (AAAA-MM-JJ)')),
                            TextField(controller: _perm, decoration: const InputDecoration(labelText: 'Date péremption (AAAA-MM-JJ)')),
                            const SizedBox(height: 8),
                            FilledButton(onPressed: _submit, child: Text(_editingId != null ? 'Modifier' : 'Ajouter')),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_products.isEmpty)
                    const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Aucun produit')))
                  else
                    ..._products.map((p) {
                      final id = parseIdOrThrow(p['id']);
                      final critique = p['est_critique'] == true;
                      return Card(
                        child: ListTile(
                          title: Text('${p['code']} — ${p['nom']}'),
                          subtitle: Text('Stock ${p['quantite_stock']} · Seuil ${p['seuil_alerte']} · ${_fcfa(p['prix_vente'])}'),
                          trailing: critique ? const Icon(Icons.warning, color: Colors.red) : null,
                          onTap: () => _openForm(p),
                          onLongPress: () => _delete(id),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _stat(String label, String value, {Color? color}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
