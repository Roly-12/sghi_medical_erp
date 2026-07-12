import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import 'route_guard.dart';
import '../screens/home_screen.dart';
import '../screens/home_landing_screen.dart';
import '../screens/about_screen.dart';
import '../screens/contact_screen.dart';
import '../screens/login_screen.dart';
import '../screens/staff_login_screen.dart';
import '../screens/register_screen.dart';
import '../screens/doctors_public_screen.dart';
import '../screens/appointments_screen.dart';
import '../screens/pharmacy_shop_screen.dart';
import '../screens/patient_home_screen.dart';
import '../screens/messages_screen.dart';
import '../screens/patient_lab_screen.dart';
import '../screens/patient_care_plan_screen.dart';
import '../screens/medication_reminders_screen.dart';
import '../screens/post_op_followup_screen.dart';
import '../screens/billing_screen.dart';
import '../screens/pharmacie_hub_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/beds_screen.dart';
import '../screens/hospitalisations_screen.dart';
import '../screens/laboratory_screen.dart';
import '../screens/parity/module_screens.dart';
import '../screens/scan_qr_screen.dart';
import '../screens/pharmacy_orders_screen.dart';
import '../screens/medecin_hub_screen.dart';
import '../screens/laboratoire_hub_screen.dart';
import '../screens/laborantin_hub_screen.dart';
import '../screens/comptable_hub_screen.dart';
import '../screens/comptable_paiements_screen.dart';
import '../screens/staff/staff_screens.dart';
import '../screens/biologiste_validation_screen.dart';
import '../screens/laborantin_screens.dart';
import '../screens/comptable_journal_screen.dart';
import '../screens/secretariat_hub_screen.dart';
import '../screens/infirmier_hub_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/medecin_agenda_screen.dart';
import '../screens/medecin_messagerie_screen.dart';
import '../screens/consultations_screen.dart';
import '../screens/prescriptions_screen.dart';
import '../screens/patients_screen.dart';
import '../screens/patient_detail_screen.dart';
import '../screens/admin_users_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/doctors_staff_screen.dart';
import '../screens/bootstrap_screen.dart';
import '../screens/installation_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/reset_password_screen.dart';
import '../screens/verify_mfa_screen.dart';
import '../screens/patient_form_screen.dart';
import '../services/auth_service.dart';

Widget _g(String route, Widget child) => RouteGuard(route: route, child: child);

Map<String, WidgetBuilder> buildAppRoutes() {
  return {
    AppRoutes.bootstrap: (_) => const BootstrapScreen(),
    AppRoutes.installation: (_) => const InstallationScreen(),
    AppRoutes.forgotPassword: (_) => const ForgotPasswordScreen(),
    AppRoutes.resetPassword: (_) => const ResetPasswordScreen(),
    AppRoutes.verifyMfa: (_) => const VerifyMfaScreen(),
    AppRoutes.accueil: (_) => const HomeLandingScreen(),
    AppRoutes.aPropos: (_) => const AboutScreen(),
    '/about': (_) => const AboutScreen(),
    AppRoutes.contact: (_) => const ContactScreen(),
    AppRoutes.login: (_) => const LoginScreen(),
    AppRoutes.loginStaff: (_) => const StaffLoginScreen(),
    AppRoutes.register: (_) => const RegisterScreen(),
    AppRoutes.medecins: (_) => const DoctorsPublicScreen(),
    AppRoutes.rendezVous: (_) => const AppointmentsScreen(),
    AppRoutes.pharmacieBoutique: (_) => const PharmacyShopScreen(),
    AppRoutes.monEspace: (_) => _g(AppRoutes.monEspace, const PatientHomeScreen()),
    AppRoutes.messages: (_) => _g(AppRoutes.messages, const MessagesScreen()),
    AppRoutes.mesResultats: (_) => _g(AppRoutes.mesResultats, const PatientLabScreen()),
    AppRoutes.monPlanSoins: (_) => _g(AppRoutes.monPlanSoins, const PatientCarePlanScreen()),
    AppRoutes.rappelsMedicaments: (_) => _g(AppRoutes.rappelsMedicaments, const MedicationRemindersScreen()),
    AppRoutes.suiviPostOp: (_) => _g(AppRoutes.suiviPostOp, const PostOpFollowupScreen()),
    AppRoutes.billing: (_) => _g(AppRoutes.billing, const BillingScreen()),
    AppRoutes.secretariat: (_) => _g(AppRoutes.secretariat, const SecretariatHubScreen()),
    AppRoutes.pharmacieHub: (_) => _g(AppRoutes.pharmacieHub, const PharmacieHubScreen()),
    AppRoutes.medecinHub: (_) => _g(AppRoutes.medecinHub, const MedecinHubScreen()),
    AppRoutes.laboratoireHub: (_) => _g(AppRoutes.laboratoireHub, const LaboratoireHubScreen()),
    AppRoutes.laboratoireLaborantinHubAlt: (_) => _g(AppRoutes.laboratoireLaborantinHubAlt, const LaborantinHubScreen()),
    AppRoutes.biologisteValidation: (_) => _g(AppRoutes.biologisteValidation, const BiologisteValidationScreen()),
    AppRoutes.biologisteResultats: (_) => _g(AppRoutes.biologisteResultats, const LaboratoryResultsScreen()),
    AppRoutes.laborantinHub: (_) => _g(AppRoutes.laborantinHub, const LaborantinHubScreen()),
    AppRoutes.laborantinDashboard: (_) => _g(AppRoutes.laborantinDashboard, const LaborantinDashboardScreen()),
    AppRoutes.laborantinSamples: (_) => _g(AppRoutes.laborantinSamples, const LaborantinSamplesScreen()),
    AppRoutes.laborantinInventory: (_) => _g(AppRoutes.laborantinInventory, const LaborantinInventoryScreen()),
    AppRoutes.laborantinResults: (_) => _g(AppRoutes.laborantinResults, const LaborantinResultsScreen()),
    AppRoutes.comptabiliteHub: (_) => _g(AppRoutes.comptabiliteHub, const ComptableHubScreen()),
    AppRoutes.comptabilitePaiements: (_) => _g(AppRoutes.comptabilitePaiements, const ComptablePaiementsScreen()),
    AppRoutes.comptabiliteJournal: (_) => _g(AppRoutes.comptabiliteJournal, const ComptableJournalScreen()),
    AppRoutes.infirmerieHub: (_) => _g(AppRoutes.infirmerieHub, const InfirmierHubScreen()),
    AppRoutes.profil: (_) => _g(AppRoutes.profil, const ProfileScreen()),
    AppRoutes.medecinAgenda: (_) => _g(AppRoutes.medecinAgenda, const MedecinAgendaScreen()),
    AppRoutes.medecinMessagerie: (_) => _g(AppRoutes.medecinMessagerie, const MedecinMessagerieScreen()),
    AppRoutes.dashboard: (_) => _g(AppRoutes.dashboard, const DashboardScreen()),
    AppRoutes.patients: (_) => _g(AppRoutes.patients, const PatientsScreen()),
    AppRoutes.patientDetail: (_) => _g(AppRoutes.patientDetail, const PatientDetailScreen()),
    AppRoutes.patientForm: (_) => _g(AppRoutes.patientForm, const PatientFormScreen()),
    AppRoutes.adminUsers: (_) => _g(AppRoutes.adminUsers, const AdminUsersScreen()),
    AppRoutes.beds: (_) => _g(AppRoutes.beds, const BedsScreen()),
    AppRoutes.hospitalisations: (_) => _g(AppRoutes.hospitalisations, const HospitalisationsScreen()),
    AppRoutes.doctors: (_) => _g(AppRoutes.doctors, const DoctorsStaffScreen()),
    AppRoutes.infrastructure: (_) => _g(AppRoutes.infrastructure, const InfrastructureScreen()),
    AppRoutes.prescriptions: (_) => _g(AppRoutes.prescriptions, const PrescriptionsScreen()),
    AppRoutes.consultations: (_) => _g(AppRoutes.consultations, const ConsultationsScreen()),
    AppRoutes.agenda: (_) => _g(AppRoutes.agenda, const StaffAgendaScreen()),
    AppRoutes.infirmerie: (_) => _g(AppRoutes.infirmerie, const InfirmerieScreen()),
    AppRoutes.audit: (_) => _g(AppRoutes.audit, const StaffAuditScreen()),
    AppRoutes.rh: (_) => _g(AppRoutes.rh, const RhScreen()),
    AppRoutes.settings: (_) => _g(AppRoutes.settings, const SettingsScreen()),
    AppRoutes.pharmacieInventaire: (_) => _g(AppRoutes.pharmacieInventaire, const PharmacyInventoryScreen()),
    AppRoutes.pharmacieCommandes: (_) => _g(AppRoutes.pharmacieCommandes, const StaffPharmacyScreen()),
    AppRoutes.pharmacieMouvement: (_) => _g(AppRoutes.pharmacieMouvement, const PharmacyMovementScreen()),
    AppRoutes.pharmacieFournisseurs: (_) => _g(AppRoutes.pharmacieFournisseurs, const PharmacySuppliersScreen()),
    AppRoutes.pharmacieHistorique: (_) => _g(AppRoutes.pharmacieHistorique, const PharmacyHistoryScreen()),
    AppRoutes.laboratory: (_) => _g(AppRoutes.laboratory, const LaboratoryScreen()),
    AppRoutes.laboratoryResults: (_) => _g(AppRoutes.laboratoryResults, const LaboratoryResultsScreen()),
    AppRoutes.reports: (_) => _g(AppRoutes.reports, const StaffReportsScreen()),
    AppRoutes.notifications: (_) => _g(AppRoutes.notifications, const StaffNotificationsScreen()),
    AppRoutes.scanQr: (_) => _g(AppRoutes.scanQr, const ScanQRScreen()),
    AppRoutes.pharmacyOrders: (_) => _g(AppRoutes.pharmacyOrders, const PharmacyOrdersScreen()),
    '/home': (_) => const _HomeEntry(),
    '/staff-agenda': (_) => _g(AppRoutes.agenda, const StaffAgendaScreen()),
    '/staff-pharmacy': (_) => _g(AppRoutes.pharmacieCommandes, const StaffPharmacyScreen()),
    '/staff-consultations': (_) => _g(AppRoutes.consultations, const ConsultationsScreen()),
    '/staff-prescriptions': (_) => _g(AppRoutes.prescriptions, const PrescriptionsScreen()),
    '/staff-doctors': (_) => _g(AppRoutes.doctors, const DoctorsStaffScreen()),
    '/staff-reports': (_) => _g(AppRoutes.reports, const StaffReportsScreen()),
    '/staff-notifications': (_) => _g(AppRoutes.notifications, const StaffNotificationsScreen()),
    '/staff-audit': (_) => _g(AppRoutes.audit, const StaffAuditScreen()),
    '/staff-settings': (_) => _g(AppRoutes.settings, const SettingsScreen()),
    '/lab': (_) => _g(AppRoutes.laboratory, const LaboratoryScreen()),
    '/lab-patient': (_) => _g(AppRoutes.mesResultats, const PatientLabScreen()),
    '/appointments': (_) => const AppointmentsScreen(),
    '/pharmacy-shop': (_) => const PharmacyShopScreen(),
  };
}

class _HomeEntry extends StatelessWidget {
  const _HomeEntry();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: AuthService.isAuthenticated(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!snap.data!) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.pushReplacementNamed(context, AppRoutes.login);
          });
          return const SizedBox.shrink();
        }
        return const HomeScreen();
      },
    );
  }
}

