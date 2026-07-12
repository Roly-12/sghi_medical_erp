import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `BiologisteHub.vue`.
class LaboratoireHubScreen extends StatefulWidget {
  const LaboratoireHubScreen({super.key});

  @override
  State<LaboratoireHubScreen> createState() => _LaboratoireHubScreenState();
}

class _LaboratoireHubScreenState extends State<LaboratoireHubScreen> {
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
      _stats = await HubStatsLoader.biologiste();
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
      title: 'Laboratoire — Biologiste',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Laboratoire — Biologiste',
        subtitle: 'Validation des résultats, supervision des analyses et audit qualité.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('À valider', _stats['aValider'] ?? '0', accent: Colors.purple),
          HubStatItem('Validés', _stats['valides'] ?? '0', accent: Colors.green),
          HubStatItem('En cours', _stats['enAttente'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('Taux validation', '${_stats['taux'] ?? '0'}%', accent: Colors.blue),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.biologisteValidation, icon: Icons.verified, title: 'Validation', desc: 'Valider et publier les résultats.', iconBg: Color(0xFFF3E8FF), iconColor: Color(0xFF7E22CE)),
          HubQuickLink(route: AppRoutes.biologisteResultats, icon: Icons.science, title: 'Résultats', desc: 'Consultation et historique des analyses.', iconBg: Color(0xFFF3E8FF), iconColor: Color(0xFF7E22CE)),
          HubQuickLink(route: AppRoutes.laboratory, icon: Icons.biotech, title: 'Prescriptions', desc: 'Examens prescrits et suivi clinique.', iconBg: Color(0xFFF3E8FF), iconColor: Color(0xFF7E22CE)),
          HubQuickLink(route: AppRoutes.notifications, icon: Icons.notifications, title: 'Notifications', desc: 'Alertes laboratoire.', iconBg: Color(0xFFF3E8FF), iconColor: Color(0xFF7E22CE)),
        ],
      ),
    );
  }
}
