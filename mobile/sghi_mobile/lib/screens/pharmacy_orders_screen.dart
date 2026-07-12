import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';
import 'pdf_viewer_screen.dart';

/// Commandes pharmacie patient — parité `PharmacyShop.vue` (onglet Mes commandes).
class PharmacyOrdersScreen extends StatefulWidget {
  const PharmacyOrdersScreen({super.key});

  @override
  State<PharmacyOrdersScreen> createState() => _PharmacyOrdersScreenState();
}

class _PharmacyOrdersScreenState extends State<PharmacyOrdersScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _commandes = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _commandes = await _api.getMesCommandes();
    } catch (_) {
      _error = 'Impossible de charger vos commandes. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  String _fcfa(dynamic v) {
    if (v is num) return '${v.toStringAsFixed(0)} FCFA';
    return '${v ?? 0} FCFA';
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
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

  String _statutLabel(String? s) {
    switch (s) {
      case 'CONFIRME':
        return 'Confirmée';
      case 'FACTUREE':
        return 'Facturée';
      case 'ANNULE':
        return 'Annulée';
      case 'EN_ATTENTE':
        return 'En attente';
      default:
        return s ?? '';
    }
  }

  String? _statusHint(String? statut, dynamic factureId) {
    if (statut == 'EN_ATTENTE') return 'En attente de validation par la pharmacie';
    if (statut == 'CONFIRME' && factureId == null) {
      return 'Commande confirmée — facture en cours de préparation';
    }
    return null;
  }

  void _openFacture(int factureId, String? numero) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          title: 'Facture ${numero ?? factureId}',
          urlPath: _api.getFacturePdfPath(factureId),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Mes commandes pharmacie',
      variant: 'patient',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/pharmacy-shop'),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Nouvelle commande'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(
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
                    )
                  : _commandes.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(child: Text('Aucune commande pour le moment')),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 88, top: 8),
                          itemCount: _commandes.length,
                          itemBuilder: (context, i) {
                            final c = _commandes[i];
                            final lignes = (c['lignes'] as List?) ?? [];
                            final statut = c['statut']?.toString();
                            final factureId = c['facture_id'];
                            final hint = _statusHint(statut, factureId);
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Commande #${c['id']}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              if (c['created_at'] != null)
                                                Text(
                                                  _formatDate(c['created_at']?.toString()),
                                                  style: TextStyle(color: Colors.grey.shade600),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Chip(
                                          label: Text(
                                            _statutLabel(statut),
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          backgroundColor: _statutColor(statut).withValues(alpha: 0.15),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    ...lignes.map((l) => Padding(
                                          padding: const EdgeInsets.only(bottom: 4),
                                          child: Text(
                                            '${l['produit']} × ${l['quantite']} — ${_fcfa(l['sous_total'] ?? l['prix_unitaire'])}',
                                            style: TextStyle(color: Colors.grey.shade800),
                                          ),
                                        )),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Total : ${_fcfa(c['montant_total'])}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.indigo,
                                      ),
                                    ),
                                    if (c['motif_annulation']?.toString().isNotEmpty == true)
                                      Container(
                                        margin: const EdgeInsets.only(top: 12),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          c['motif_annulation'].toString(),
                                          style: const TextStyle(color: Colors.red),
                                        ),
                                      ),
                                    if (hint != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                          hint,
                                          style: TextStyle(
                                            color: statut == 'CONFIRME' ? Colors.amber.shade800 : Colors.grey.shade600,
                                          ),
                                        ),
                                      ),
                                    if (factureId != null) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        'Facture ${c['numero_facture'] ?? ''} émise',
                                        style: TextStyle(color: Colors.blue.shade700),
                                      ),
                                      Row(
                                        children: [
                                          TextButton(
                                            onPressed: () => Navigator.pushNamed(context, '/billing'),
                                            child: const Text('Voir mes factures →'),
                                          ),
                                          TextButton.icon(
                                            onPressed: () => _openFacture(
                                              factureId is int ? factureId : int.parse('$factureId'),
                                              c['numero_facture']?.toString(),
                                            ),
                                            icon: const Icon(Icons.print, size: 18),
                                            label: const Text('Imprimer'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
    );
  }
}
