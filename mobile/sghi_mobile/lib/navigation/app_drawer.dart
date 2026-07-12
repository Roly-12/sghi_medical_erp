import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../services/site_settings_service.dart';
import '../widgets/branding_header.dart';
import '../services/theme_settings_service.dart';

/// Menu latéral aligné sur `frontend/src/components/Sidebar.vue`.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, this.variant = 'patient'});

  final String variant;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: FutureBuilder<Map<String, dynamic>>(
        future: _loadContext(),
        builder: (context, snap) {
          final auth = snap.data?['auth'] == true;
          final role = snap.data?['role'] as String?;
          final isStaff = role != null && AuthService.staffRoles.contains(role);
          final isPatient = auth && !isStaff;

          final main = variant == 'patient' || isPatient
              ? (auth && isPatient ? _patientConnected() : _publicMain())
              : _staffMain(role);
          final secondary = isStaff ? _staffSecondary(role, main) : <_Item>[];
          final footer = const [
            _Item(AppRoutes.aPropos, Icons.info_outline, 'À propos'),
            _Item(AppRoutes.contact, Icons.contact_mail, 'Contact'),
          ];

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      SiteSettingsService.instance.primaryColor,
                      SiteSettingsService.instance.primaryColor.withValues(alpha: 0.75),
                    ],
                  ),
                ),
                child: BrandingHeader(
                  variant: 'dark',
                  compact: true,
                  subtitle: isStaff
                      ? _roleLabel(role)
                      : (auth ? 'Espace patient · Brazzaville' : 'Visiteur · CHU Brazzaville'),
                ),
              ),
              ListenableBuilder(
                listenable: ThemeSettingsService.instance,
                builder: (context, _) => ListTile(
                  leading: Icon(
                    ThemeSettingsService.instance.darkMode ? Icons.light_mode : Icons.dark_mode,
                  ),
                  title: Text(
                    ThemeSettingsService.instance.darkMode ? 'Mode clair' : 'Mode sombre',
                  ),
                  onTap: () {
                    ThemeSettingsService.instance.setDarkMode(
                      !ThemeSettingsService.instance.darkMode,
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              _section(
                auth && isPatient ? 'Mon parcours patient' : 'Navigation',
                main,
                context,
              ),
              if (secondary.isNotEmpty) _section('Modules', secondary, context),
              _section('Informations', footer, context),
              if (auth)
                ListTile(
                  leading: const Icon(Icons.account_circle),
                  title: const Text('Mon profil'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, AppRoutes.profil);
                  },
                ),
              if (auth)
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Déconnexion', style: TextStyle(color: Colors.red)),
                  onTap: () async {
                    await AuthService.logout();
                    if (context.mounted) {
                      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.accueil, (_) => false);
                    }
                  },
                )
              else ...[
                ListTile(
                  leading: const Icon(Icons.login),
                  title: const Text('Connexion'),
                  onTap: () => Navigator.pushNamed(context, AppRoutes.login),
                ),
                ListTile(
                  leading: const Icon(Icons.person_add),
                  title: const Text('Créer un compte'),
                  onTap: () => Navigator.pushNamed(context, AppRoutes.register),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<Map<String, dynamic>> _loadContext() async {
    final auth = await AuthService.isAuthenticated();
    final role = await AuthService.getRole();
    return {'auth': auth, 'role': role};
  }

  static List<_Item> _publicMain() => [
        const _Item(AppRoutes.accueil, Icons.home, 'Accueil'),
        const _Item(AppRoutes.medecins, Icons.medical_services, 'Médecins'),
        const _Item(AppRoutes.rendezVous, Icons.calendar_month, 'Rendez-vous'),
        const _Item(AppRoutes.pharmacieBoutique, Icons.medication, 'Pharmacie'),
      ];

  /// Une seule liste verticale (comme la sidebar web patient).
  static List<_Item> _patientConnected() => [
        const _Item(AppRoutes.monEspace, Icons.dashboard, 'Mon espace'),
        const _Item(AppRoutes.profil, Icons.account_circle, 'Mon profil'),
        const _Item(AppRoutes.accueil, Icons.home, 'Accueil'),
        const _Item(AppRoutes.medecins, Icons.medical_services, 'Médecins'),
        const _Item(AppRoutes.rendezVous, Icons.calendar_month, 'Rendez-vous'),
        const _Item(AppRoutes.pharmacieBoutique, Icons.medication, 'Pharmacie'),
        const _Item(AppRoutes.monPlanSoins, Icons.healing, 'Plan de soins'),
        const _Item(AppRoutes.rappelsMedicaments, Icons.alarm, 'Rappels médicaments'),
        const _Item(AppRoutes.suiviPostOp, Icons.monitor_heart, 'Suivi post-op'),
        const _Item(AppRoutes.messages, Icons.chat, 'Messages'),
        const _Item(AppRoutes.mesResultats, Icons.science, 'Résultats labo'),
        const _Item(AppRoutes.billing, Icons.receipt_long, 'Mes factures'),
      ];

  static List<_Item> _staffMain(String? role) {
    final all = [
      const _Item(AppRoutes.dashboard, Icons.dashboard, 'Tableau de bord'),
      const _Item(AppRoutes.secretariat, Icons.support_agent, 'Secrétariat'),
      const _Item(AppRoutes.pharmacieHub, Icons.local_pharmacy, 'Pharmacie CHU'),
      const _Item(AppRoutes.patients, Icons.people, 'Patients'),
      const _Item(AppRoutes.consultations, Icons.medical_information, 'Consultations'),
      const _Item(AppRoutes.agenda, Icons.calendar_month, 'Agenda RDV'),
      const _Item(AppRoutes.infirmerie, Icons.monitor_heart, 'Infirmerie'),
      const _Item(AppRoutes.beds, Icons.bed, 'Lits'),
      const _Item(AppRoutes.hospitalisations, Icons.local_hospital, 'Hospitalisations'),
      const _Item(AppRoutes.prescriptions, Icons.medication, 'Prescriptions'),
      const _Item(AppRoutes.doctors, Icons.badge, 'Médecins'),
      const _Item(AppRoutes.pharmacieInventaire, Icons.inventory_2, 'Inventaire'),
      const _Item(AppRoutes.pharmacieCommandes, Icons.shopping_cart, 'Commandes patients'),
      const _Item(AppRoutes.pharmacieMouvement, Icons.swap_horiz, 'Mouvements'),
      const _Item(AppRoutes.pharmacieFournisseurs, Icons.local_shipping, 'Fournisseurs'),
      const _Item(AppRoutes.pharmacieHistorique, Icons.history, 'Historique pharma'),
      const _Item(AppRoutes.laboratory, Icons.science, 'Laboratoire'),
      const _Item(AppRoutes.laboratoryResults, Icons.biotech, 'Résultats labo'),
      const _Item(AppRoutes.billing, Icons.receipt_long, 'Facturation'),
      const _Item(AppRoutes.reports, Icons.analytics, 'Rapports'),
      const _Item(AppRoutes.infrastructure, Icons.domain, 'Infrastructure'),
      const _Item(AppRoutes.notifications, Icons.notifications, 'Notifications'),
      const _Item(AppRoutes.rh, Icons.groups, 'RH'),
      const _Item(AppRoutes.audit, Icons.history, 'Audit'),
      const _Item(AppRoutes.adminUsers, Icons.admin_panel_settings, 'Utilisateurs'),
      const _Item(AppRoutes.settings, Icons.settings, 'Paramètres'),
      const _Item(AppRoutes.scanQr, Icons.qr_code_scanner, 'Scanner QR'),
    ];
    switch (role) {
      case 'SECRETAIRE':
        return all.where((i) => [
              AppRoutes.secretariat,
              AppRoutes.patients,
              AppRoutes.agenda,
              AppRoutes.consultations,
              AppRoutes.pharmacieCommandes,
              AppRoutes.billing,
              AppRoutes.scanQr,
            ].contains(i.path)).toList();
      case 'PHARMACIEN':
        return all.where((i) => [
              AppRoutes.pharmacieHub,
              AppRoutes.pharmacieInventaire,
              AppRoutes.pharmacieCommandes,
              AppRoutes.pharmacieMouvement,
              AppRoutes.pharmacieFournisseurs,
              AppRoutes.pharmacieHistorique,
              AppRoutes.billing,
              AppRoutes.scanQr,
            ].contains(i.path)).toList();
      case 'LABORANTIN':
        return [
          const _Item(AppRoutes.laborantinDashboard, Icons.dashboard, 'Tableau de bord'),
          const _Item(AppRoutes.laborantinSamples, Icons.inventory_2, 'Échantillons'),
          const _Item(AppRoutes.laborantinResults, Icons.science, 'Saisie résultats'),
          const _Item(AppRoutes.laborantinInventory, Icons.biotech, 'Inventaire'),
          const _Item(AppRoutes.notifications, Icons.notifications, 'Notifications'),
        ];
      case 'BIOLOGISTE':
        return [
          const _Item(AppRoutes.laboratoireHub, Icons.dashboard, 'Tableau de bord'),
          const _Item(AppRoutes.biologisteValidation, Icons.verified, 'Validation'),
          const _Item(AppRoutes.biologisteResultats, Icons.science, 'Résultats'),
          const _Item(AppRoutes.laboratory, Icons.biotech, 'Prescriptions labo'),
          const _Item(AppRoutes.notifications, Icons.notifications, 'Notifications'),
        ];
      case 'COMPTABLE':
        return [
          const _Item(AppRoutes.comptabiliteHub, Icons.account_balance, 'Comptabilité'),
          const _Item(AppRoutes.comptabilitePaiements, Icons.payments, 'Paiements espèces'),
          const _Item(AppRoutes.comptabiliteJournal, Icons.menu_book, 'Journal'),
          const _Item(AppRoutes.billing, Icons.receipt_long, 'Factures'),
        ];
      case 'MEDECIN':
        return [
          const _Item(AppRoutes.medecinHub, Icons.medical_services, 'Espace médecin'),
          const _Item(AppRoutes.medecinAgenda, Icons.calendar_month, 'Mon agenda'),
          const _Item(AppRoutes.medecinMessagerie, Icons.chat, 'Messages patients'),
          const _Item(AppRoutes.patients, Icons.people, 'Patients'),
          const _Item(AppRoutes.consultations, Icons.medical_information, 'Consultations'),
          const _Item(AppRoutes.prescriptions, Icons.medication, 'Prescriptions'),
          const _Item(AppRoutes.laboratory, Icons.science, 'Laboratoire'),
          const _Item(AppRoutes.notifications, Icons.notifications, 'Notifications'),
        ];
      case 'INFIRMIER':
        return [
          const _Item(AppRoutes.infirmerieHub, Icons.monitor_heart, 'Espace infirmier'),
          const _Item(AppRoutes.infirmerie, Icons.healing, 'Infirmerie'),
          const _Item(AppRoutes.patients, Icons.people, 'Patients'),
          const _Item(AppRoutes.beds, Icons.bed, 'Lits'),
          const _Item(AppRoutes.hospitalisations, Icons.local_hospital, 'Hospitalisations'),
          const _Item(AppRoutes.consultations, Icons.medical_information, 'Consultations'),
          const _Item(AppRoutes.scanQr, Icons.qr_code_scanner, 'Scanner QR'),
        ];
      case 'ADMIN':
      case 'SUPER_ADMIN':
        return all;
      default:
        return [all.first, all[3], all[8], all[9], all[18]];
    }
  }

  static List<_Item> _staffSecondary(String? role, List<_Item> main) {
    final all = _staffMain(role);
    final mainPaths = main.map((e) => e.path).toSet();
    return all.where((i) => !mainPaths.contains(i.path)).toList();
  }

  static Widget _section(String title, List<_Item> items, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(title.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
        ...items.map((i) => ListTile(
              leading: Icon(i.icon, size: 22),
              title: Text(i.label),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, i.path);
              },
            )),
      ],
    );
  }

  static String _roleLabel(String? role) {
    const m = {
      'SECRETAIRE': 'Secrétariat',
      'PHARMACIEN': 'Pharmacie',
      'MEDECIN': 'Médecin',
      'LABORANTIN': 'Laborantin',
      'BIOLOGISTE': 'Biologiste',
      'COMPTABLE': 'Comptabilité',
      'INFIRMIER': 'Infirmier(ère)',
      'ADMIN': 'Administrateur',
      'SUPER_ADMIN': 'Super admin',
    };
    return m[role] ?? 'Personnel';
  }
}

class _Item {
  const _Item(this.path, this.icon, this.label);
  final String path;
  final IconData icon;
  final String label;
}
