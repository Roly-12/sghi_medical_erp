import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `PharmacieHub.vue`.
class PharmacieHubScreen extends StatefulWidget {
  const PharmacieHubScreen({super.key});

  @override
  State<PharmacieHubScreen> createState() => _PharmacieHubScreenState();
}

class _PharmacieHubScreenState extends State<PharmacieHubScreen> {
  HubUserContext? _user;
  Map<String, String> _stats = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await HubUserContext.load();
    try {
      _stats = await HubStatsLoader.pharmacie();
    } catch (_) {
      _stats = {};
    }
    if (mounted) {
      setState(() {
        _user = user;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Pharmacie hospitalière',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Pharmacie hospitalière',
        subtitle: 'Gestion des stocks, dispensation et commandes patients du CHU.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Produits en stock', _stats['produits'] ?? '0'),
          HubStatItem('Stock critique', _stats['critiques'] ?? '0', accent: Colors.red),
          HubStatItem('Commandes en attente', _stats['commandes'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('Mouvements aujourd\'hui', _stats['mouvements'] ?? '0', accent: Colors.blue),
        ],
        quickLinks: [
          HubQuickLink(route: AppRoutes.pharmacieInventaire, icon: Icons.inventory_2, title: 'Inventaire', desc: 'Stock, alertes rupture et produits critiques.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
          HubQuickLink(route: AppRoutes.pharmacieCommandes, icon: Icons.shopping_cart, title: 'Commandes patients', desc: 'Valider et préparer les commandes en ligne.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
          HubQuickLink(route: AppRoutes.pharmacieMouvement, icon: Icons.swap_horiz, title: 'Mouvements', desc: 'Entrées, sorties et ajustements de stock.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
          HubQuickLink(route: AppRoutes.pharmacieFournisseurs, icon: Icons.local_shipping, title: 'Fournisseurs', desc: 'Référentiel et contacts fournisseurs.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
          HubQuickLink(route: AppRoutes.pharmacieHistorique, icon: Icons.history, title: 'Historique', desc: 'Traçabilité des opérations pharmacie.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
          HubQuickLink(route: AppRoutes.billing, icon: Icons.receipt_long, title: 'Facturation', desc: 'Factures liées aux dispensations.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.copper),
        ],
      ),
    );
  }
}
