import 'package:flutter/material.dart';
import '../services/api_service.dart';

class PharmacyOrdersScreen extends StatefulWidget {
  const PharmacyOrdersScreen({super.key});

  @override
  State<PharmacyOrdersScreen> createState() => _PharmacyOrdersScreenState();
}

class _PharmacyOrdersScreenState extends State<PharmacyOrdersScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _commandes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _commandes = await _api.getMesCommandes();
    } catch (_) {}
    setState(() => _loading = false);
  }

  Color _statutColor(String? s) {
    switch (s) {
      case 'CONFIRME':
      case 'FACTUREE':
        return Colors.green;
      case 'ANNULE':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes commandes pharmacie'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/pharmacy-shop'),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Nouvelle commande'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _commandes.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Aucune commande')),
                    ])
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: _commandes.length,
                      itemBuilder: (context, i) {
                        final c = _commandes[i];
                        final lignes = (c['lignes'] as List?) ?? [];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ExpansionTile(
                            title: Text('Commande #${c['id']}'),
                            subtitle: Text('${c['montant_total']} FCFA'),
                            trailing: Chip(
                              label: Text(c['statut']?.toString() ?? '', style: const TextStyle(fontSize: 11)),
                              backgroundColor: _statutColor(c['statut']?.toString()).withValues(alpha: 0.15),
                            ),
                            children: [
                              ...lignes.map((l) => ListTile(
                                    dense: true,
                                    title: Text(l['produit']?.toString() ?? ''),
                                    trailing: Text('x${l['quantite']}'),
                                  )),
                              if (c['motif_annulation']?.toString().isNotEmpty == true)
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text('Motif annulation : ${c['motif_annulation']}', style: const TextStyle(color: Colors.red)),
                                ),
                              if (c['facture_id'] != null)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => Navigator.pushNamed(context, '/billing'),
                                    icon: const Icon(Icons.receipt),
                                    label: Text('Facture ${c['numero_facture'] ?? ''}'),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
