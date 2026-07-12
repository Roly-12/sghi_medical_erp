import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `InfirmierHub.vue`.
class InfirmierHubScreen extends StatefulWidget {
  const InfirmierHubScreen({super.key});

  @override
  State<InfirmierHubScreen> createState() => _InfirmierHubScreenState();
}

class _InfirmierHubScreenState extends State<InfirmierHubScreen> {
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
      _stats = await HubStatsLoader.infirmier();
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
      title: 'Espace infirmier(ère)',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Espace infirmier(ère)',
        subtitle: 'Soins, constantes vitales et logistique des lits.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Patients sous soins', _stats['patients'] ?? '0'),
          HubStatItem('Alertes doses omises', _stats['alertes'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('Constantes saisies', _stats['constantes'] ?? '0', accent: Colors.blue),
          HubStatItem('Plans de soins', _stats['plans'] ?? '0', accent: Colors.green),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.infirmerie, icon: Icons.monitor_heart, title: 'Infirmerie', desc: 'Constantes, graphiques, plans de soins.', iconBg: Color(0xFFFFE4E6), iconColor: Color(0xFFBE123C)),
          HubQuickLink(route: AppRoutes.patients, icon: Icons.groups, title: 'Patients', desc: 'Dossiers et identifiants.', iconBg: Color(0xFFFFE4E6), iconColor: Color(0xFFBE123C)),
          HubQuickLink(route: AppRoutes.beds, icon: Icons.bed, title: 'Lits', desc: 'Occupation et disponibilités.', iconBg: Color(0xFFFFE4E6), iconColor: Color(0xFFBE123C)),
          HubQuickLink(route: AppRoutes.hospitalisations, icon: Icons.local_hospital, title: 'Hospitalisations', desc: 'Suivi des séjours.', iconBg: Color(0xFFFFE4E6), iconColor: Color(0xFFBE123C)),
          HubQuickLink(route: AppRoutes.consultations, icon: Icons.medical_information, title: 'Consultations', desc: 'Lecture des passages.', iconBg: Color(0xFFFFE4E6), iconColor: Color(0xFFBE123C)),
        ],
      ),
    );
  }
}
