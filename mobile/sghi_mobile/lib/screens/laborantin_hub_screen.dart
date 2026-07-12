import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `LaborantinHub.vue`.
class LaborantinHubScreen extends StatefulWidget {
  const LaborantinHubScreen({super.key});

  @override
  State<LaborantinHubScreen> createState() => _LaborantinHubScreenState();
}

class _LaborantinHubScreenState extends State<LaborantinHubScreen> {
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
      _stats = await HubStatsLoader.laborantin();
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
      title: 'Laboratoire — Laborantin',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Laboratoire — Laborantin',
        subtitle: 'Prélèvements, échantillons, saisie des résultats et inventaire réactifs.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('En attente', _stats['en_attente'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('En cours', _stats['en_cours'] ?? '0', accent: Colors.blue),
          HubStatItem('Terminés', _stats['termines'] ?? '0', accent: Colors.green),
          HubStatItem('Urgents', _stats['urgents'] ?? '0', accent: Colors.red),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.laborantinSamples, icon: Icons.inventory_2, title: 'Échantillons', desc: 'File d\'attente et priorités.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.teal),
          HubQuickLink(route: AppRoutes.laboratory, icon: Icons.add_circle, title: 'Nouvel examen', desc: 'Prescrire une analyse.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.teal),
          HubQuickLink(route: AppRoutes.laborantinResults, icon: Icons.science, title: 'Saisie résultats', desc: 'Entrer et contrôler les résultats.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.teal),
          HubQuickLink(route: AppRoutes.laborantinInventory, icon: Icons.biotech, title: 'Inventaire', desc: 'Réactifs et consommables.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.teal),
          HubQuickLink(route: AppRoutes.notifications, icon: Icons.notifications, title: 'Notifications', desc: 'Alertes et messages.', iconBg: SghiTheme.tealSoft, iconColor: SghiTheme.teal),
        ],
      ),
    );
  }
}
