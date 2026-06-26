import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../widgets/app_scaffold.dart';

/// Équivalent `PharmacieHub.vue`.
class PharmacieHubScreen extends StatelessWidget {
  const PharmacieHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cards = <Map<String, dynamic>>[
      {'route': AppRoutes.pharmacieInventaire, 'icon': Icons.inventory_2, 'title': 'Inventaire', 'desc': 'Stock et alertes'},
      {'route': AppRoutes.pharmacieCommandes, 'icon': Icons.shopping_cart, 'title': 'Commandes patients', 'desc': 'Validation commandes'},
      {'route': AppRoutes.pharmacieMouvement, 'icon': Icons.swap_horiz, 'title': 'Mouvements', 'desc': 'Entrées / sorties'},
      {'route': AppRoutes.pharmacieFournisseurs, 'icon': Icons.local_shipping, 'title': 'Fournisseurs', 'desc': 'Référentiel'},
      {'route': AppRoutes.pharmacieHistorique, 'icon': Icons.history, 'title': 'Historique', 'desc': 'Traçabilité'},
      {'route': AppRoutes.billing, 'icon': Icons.receipt_long, 'title': 'Facturation', 'desc': 'Factures pharma'},
    ];
    return AppScaffold(
      title: 'Pharmacie CHU',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: cards
            .map((c) => Card(
                  child: ListTile(
                    leading: Icon(c['icon'] as IconData, color: Colors.indigo),
                    title: Text(c['title'] as String),
                    subtitle: Text(c['desc'] as String),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pushNamed(context, c['route'] as String),
                  ),
                ))
            .toList(),
      ),
    );
  }
}
