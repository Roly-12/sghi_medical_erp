import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';

class PharmacyShopScreen extends StatefulWidget {
  const PharmacyShopScreen({super.key});

  @override
  State<PharmacyShopScreen> createState() => _PharmacyShopScreenState();
}

class _PharmacyShopScreenState extends State<PharmacyShopScreen> {
  final _api = ApiService();
  final _notesController = TextEditingController();
  List<Map<String, dynamic>> _produits = [];
  final Map<int, int> _cart = {};
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _produits = await _api.getPublicPharmacyProducts();
    } catch (_) {
      _error = 'Impossible de charger la boutique. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  double get _total {
    var sum = 0.0;
    for (final e in _cart.entries) {
      final p = _produits.firstWhere((x) => x['id'] == e.key, orElse: () => {});
      if (p.isNotEmpty) {
        sum += (p['prix_vente'] as num? ?? 0).toDouble() * e.value;
      }
    }
    return sum;
  }

  Future<void> _submit() async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Panier vide')));
      return;
    }
    setState(() => _submitting = true);
    try {
      final res = await _api.createPharmacyOrder(
        lignes: _cart.entries.map((e) => {'produit_id': e.key, 'quantite': e.value}).toList(),
        notes: _notesController.text,
      );
      if (mounted) {
        if (res['success'] == true) {
          setState(() => _cart.clear());
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Commande envoyée — suivi dans Mes commandes')),
          );
          Navigator.pushReplacementNamed(context, '/pharmacy-orders');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res['error']?.toString() ?? 'Erreur')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Boutique pharmacie'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Badge(label: Text('${_cart.length}'), child: const Icon(Icons.shopping_cart)),
            onPressed: _cart.isEmpty ? null : () => _showCartSheet(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(_error!, textAlign: TextAlign.center),
                            ),
                            const SizedBox(height: 12),
                            TextButton(onPressed: _load, child: const Text('Réessayer')),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _produits.length,
              itemBuilder: (_, i) {
                final p = _produits[i];
                final id = parseIdOrThrow(p['id']);
                final qty = _cart[id] ?? 0;
                return Card(
                  child: ListTile(
                    title: Text(p['nom']?.toString() ?? ''),
                    subtitle: Text('${p['prix_vente']} FCFA · Stock ${p['quantite_stock']}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: qty > 0
                              ? () => setState(() {
                                    if (qty <= 1) {
                                      _cart.remove(id);
                                    } else {
                                      _cart[id] = qty - 1;
                                    }
                                  })
                              : null,
                        ),
                        Text('$qty'),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(() => _cart[id] = qty + 1),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: _cart.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _submitting ? null : _showCartSheet,
              icon: const Icon(Icons.check),
              label: Text('Commander (${_total.toStringAsFixed(0)} FCFA)'),
            ),
    );
  }

  void _showCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Panier (${_cart.length} article(s))', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ..._cart.entries.map((e) {
              final p = _produits.firstWhere((x) => x['id'] == e.key);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p['nom']?.toString() ?? ''),
                trailing: Text('x${e.value}'),
              );
            }),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Notes (optionnel)', border: OutlineInputBorder()),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () {
                      Navigator.pop(ctx);
                      _submit();
                    },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, padding: const EdgeInsets.symmetric(vertical: 14)),
              child: Text('Confirmer — ${_total.toStringAsFixed(0)} FCFA'),
            ),
          ],
        ),
      ),
    );
  }
}
