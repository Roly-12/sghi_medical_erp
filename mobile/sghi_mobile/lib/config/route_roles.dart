import 'app_routes.dart';

/// Rôles autorisés par route — aligné sur `frontend/src/router/index.js`.
class RouteRoles {
  RouteRoles._();

  static const staff = {
    'ADMIN',
    'SUPER_ADMIN',
    'SECRETAIRE',
    'MEDECIN',
    'INFIRMIER',
    'PHARMACIEN',
    'LABORANTIN',
    'BIOLOGISTE',
    'COMPTABLE',
  };

  static const _map = <String, Set<String>>{
    AppRoutes.monEspace: {'PATIENT'},
    AppRoutes.messages: {'PATIENT'},
    AppRoutes.medecinMessagerie: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN'},
    AppRoutes.mesResultats: {'PATIENT'},
    AppRoutes.monPlanSoins: {'PATIENT'},
    AppRoutes.rappelsMedicaments: {'PATIENT'},
    AppRoutes.suiviPostOp: {'PATIENT'},
    AppRoutes.billing: {
      'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN', 'COMPTABLE', 'PATIENT',
    },
    AppRoutes.secretariat: {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'},
    AppRoutes.pharmacieHub: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'},
    AppRoutes.medecinHub: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN'},
    AppRoutes.medecinAgenda: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN'},
    AppRoutes.laboratoireLaborantinHubAlt: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.laboratoireHub: {'ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'},
    AppRoutes.biologisteValidation: {'ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'},
    AppRoutes.biologisteResultats: {'ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'},
    AppRoutes.laborantinHub: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.comptabiliteHub: {'ADMIN', 'SUPER_ADMIN', 'COMPTABLE'},
    AppRoutes.comptabilitePaiements: {'ADMIN', 'SUPER_ADMIN', 'COMPTABLE'},
    AppRoutes.comptabiliteJournal: {'ADMIN', 'SUPER_ADMIN', 'COMPTABLE'},
    AppRoutes.infirmerieHub: {'ADMIN', 'SUPER_ADMIN', 'INFIRMIER'},
    AppRoutes.dashboard: staff,
    AppRoutes.patients: {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER'},
    AppRoutes.patientForm: {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER'},
    AppRoutes.patientDetail: {
      'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
      'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE',
    },
    AppRoutes.beds: staff,
    AppRoutes.hospitalisations: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'INFIRMIER'},
    AppRoutes.doctors: {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'},
    AppRoutes.infrastructure: {'ADMIN', 'SUPER_ADMIN'},
    AppRoutes.prescriptions: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN'},
    AppRoutes.consultations: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'SECRETAIRE', 'INFIRMIER'},
    AppRoutes.agenda: {'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN'},
    AppRoutes.infirmerie: {'ADMIN', 'SUPER_ADMIN', 'INFIRMIER', 'MEDECIN'},
    AppRoutes.audit: {'ADMIN', 'SUPER_ADMIN'},
    AppRoutes.rh: {'ADMIN', 'SUPER_ADMIN'},
    AppRoutes.settings: {'ADMIN', 'SUPER_ADMIN'},
    AppRoutes.adminUsers: {'ADMIN', 'SUPER_ADMIN'},
    AppRoutes.profil: {...staff, 'PATIENT'},
    AppRoutes.pharmacieInventaire: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'},
    AppRoutes.pharmacieCommandes: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN', 'SECRETAIRE'},
    AppRoutes.pharmacieMouvement: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'},
    AppRoutes.pharmacieFournisseurs: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'},
    AppRoutes.pharmacieHistorique: {'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'},
    AppRoutes.laboratory: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'BIOLOGISTE', 'LABORANTIN'},
    AppRoutes.laboratoryResults: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'BIOLOGISTE'},
    AppRoutes.laborantinDashboard: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.laborantinSamples: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.laborantinInventory: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.laborantinResults: {'ADMIN', 'SUPER_ADMIN', 'LABORANTIN'},
    AppRoutes.reports: {'ADMIN', 'SUPER_ADMIN', 'MEDECIN'},
    AppRoutes.notifications: staff,
    AppRoutes.scanQr: staff,
    AppRoutes.pharmacyOrders: {'PATIENT'},
  };

  static Set<String>? allowedRoles(String route) {
    final normalized = _normalize(route);
    return _map[normalized];
  }

  static String _normalize(String route) {
    const aliases = {
      '/about': AppRoutes.aPropos,
      '/staff-agenda': AppRoutes.agenda,
      '/staff-pharmacy': AppRoutes.pharmacieCommandes,
      '/staff-consultations': AppRoutes.consultations,
      '/staff-prescriptions': AppRoutes.prescriptions,
      '/staff-doctors': AppRoutes.doctors,
      '/staff-reports': AppRoutes.reports,
      '/staff-notifications': AppRoutes.notifications,
      '/staff-audit': AppRoutes.audit,
      '/staff-settings': AppRoutes.settings,
      '/lab': AppRoutes.laboratory,
      '/lab-patient': AppRoutes.mesResultats,
      '/pharmacy-orders': AppRoutes.pharmacyOrders,
    };
    return aliases[route] ?? route;
  }
}
