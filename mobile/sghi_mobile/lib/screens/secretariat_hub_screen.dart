import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `SecretariatHub.vue`.
class SecretariatHubScreen extends StatefulWidget {
  const SecretariatHubScreen({super.key});

  @override
  State<SecretariatHubScreen> createState() => _SecretariatHubScreenState();
}

class _SecretariatHubScreenState extends State<SecretariatHubScreen> {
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
      _stats = await HubStatsLoader.secretariat();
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
      title: 'Secrétariat médical',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Secrétariat médical',
        subtitle: 'Accueil, agenda, consultations et facturation — votre poste de gestion CHU.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Patients enregistrés', _stats['patients'] ?? '0'),
          HubStatItem('RDV aujourd\'hui', _stats['rdv'] ?? '0', accent: SghiTheme.teal),
          HubStatItem('Factures en attente', _stats['factures'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('Médecins actifs', _stats['medecins'] ?? '0', accent: Colors.purple),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.agenda, icon: Icons.calendar_month, title: 'Agenda RDV', desc: 'Confirmer et planifier les rendez-vous patients.'),
          HubQuickLink(route: AppRoutes.consultations, icon: Icons.medical_services, title: 'Consultations', desc: 'Enregistrer les passages et orientations.'),
          HubQuickLink(route: AppRoutes.patients, icon: Icons.groups, title: 'Dossiers patients', desc: 'Rechercher et mettre à jour les fiches.'),
          HubQuickLink(route: AppRoutes.pharmacieCommandes, icon: Icons.shopping_cart, title: 'Commandes pharmacie', desc: 'Suivre les commandes en ligne des patients.'),
          HubQuickLink(route: AppRoutes.billing, icon: Icons.receipt_long, title: 'Facturation', desc: 'Émettre factures, assurances et paiements.'),
          HubQuickLink(route: AppRoutes.doctors, icon: Icons.badge, title: 'Annuaire médecins', desc: 'Consulter les praticiens et spécialités.'),
        ],
      ),
    );
  }
}
