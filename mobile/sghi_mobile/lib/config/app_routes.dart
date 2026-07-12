/// Chemins alignés sur `frontend/src/router/index.js` (même API / même base PostgreSQL).
class AppRoutes {
  AppRoutes._();

  static const accueil = '/accueil';
  static const aPropos = '/a-propos';
  static const contact = '/contact';
  static const login = '/login';
  static const loginStaff = '/login-staff';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const register = '/register';
  static const verifyMfa = '/verify-mfa';
  static const installation = '/installation';
  static const bootstrap = '/bootstrap';
  static const patientForm = '/patient-form';

  static const medecins = '/medecins';
  static const rendezVous = '/rendez-vous';
  static const pharmacieBoutique = '/pharmacie-boutique';

  static const monEspace = '/mon-espace';
  static const messages = '/messages';
  static const mesResultats = '/mes-resultats';
  static const monPlanSoins = '/mon-plan-soins';
  static const rappelsMedicaments = '/rappels-medicaments';
  static const suiviPostOp = '/suivi-post-op';
  static const billing = '/billing';

  static const secretariat = '/secretariat';
  static const pharmacieHub = '/pharmacie-hub';
  static const medecinHub = '/medecin';
  static const laboratoireHub = '/laboratoire/biologiste';
  static const biologisteValidation = '/laboratoire/biologiste/validation';
  static const biologisteResultats = '/laboratoire/biologiste/resultats';
  static const laborantinHub = '/laboratoire/laborantin/hub';
  static const laborantinDashboard = '/laboratoire/laborantin';
  static const laborantinSamples = '/laboratoire/laborantin/samples';
  static const laborantinInventory = '/laboratoire/laborantin/inventory';
  static const laborantinResults = '/laboratoire/laborantin/results';
  static const comptabiliteHub = '/comptabilite-hub';
  static const comptabilitePaiements = '/comptabilite/paiements';
  static const comptabiliteJournal = '/comptabilite/journal';
  static const infirmerieHub = '/infirmerie-hub';

  static const dashboard = '/dashboard';
  static const patients = '/patients';
  static const beds = '/beds';
  static const hospitalisations = '/hospitalisations';
  static const doctors = '/doctors';
  static const infrastructure = '/infrastructure';
  static const prescriptions = '/prescriptions';
  static const consultations = '/consultations';
  static const agenda = '/agenda';
  static const infirmerie = '/infirmerie';
  static const audit = '/audit';
  static const rh = '/rh';
  static const settings = '/settings';

  static const pharmacieInventaire = '/pharmacie/inventaire';
  static const pharmacieCommandes = '/pharmacie/commandes';
  static const pharmacyOrders = '/pharmacy-orders';
  static const pharmacieMouvement = '/pharmacie/mouvement';
  static const pharmacieFournisseurs = '/pharmacie/fournisseurs';
  static const pharmacieHistorique = '/pharmacie/historique';

  static const laboratory = '/laboratory';
  static const laboratoryResults = '/laboratory/results';
  static const reports = '/reports';
  static const notifications = '/notifications';
  static const scanQr = '/scan-qr';

  static const profil = '/profil';
  static const medecinAgenda = '/medecin/agenda';
  static const medecinMessagerie = '/medecin/messagerie';
  static const patientDetail = '/patient-detail';
  static const adminUsers = '/admin/users';
  /// Alias frontend (`LaboratoireHub` pour le rôle laborantin).
  static const laboratoireLaborantinHubAlt = '/laboratoire/laborantin-hub';

  /// Parcours public sans connexion (comme `GUEST_PUBLIC_PATHS` web).
  static const guestPaths = {
    accueil,
    aPropos,
    contact,
    login,
    loginStaff,
    register,
    verifyMfa,
    forgotPassword,
    resetPassword,
    installation,
    bootstrap,
    medecins,
    rendezVous,
    pharmacieBoutique,
  };

  static bool isGuestPath(String? path) {
    if (path == null) return false;
    return guestPaths.contains(path);
  }
}
