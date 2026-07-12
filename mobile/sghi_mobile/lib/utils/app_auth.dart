import '../config/app_routes.dart';
import '../services/auth_service.dart';

/// Même logique que `frontend/src/utils/auth.js` → `getHomeRoute`.
class AppAuth {
  static Future<String> getHomeRoute() async {
    final role = await AuthService.getRole();
    if (role == 'SECRETAIRE') return AppRoutes.secretariat;
    if (role == 'PHARMACIEN') return AppRoutes.pharmacieHub;
    if (role == 'MEDECIN') return AppRoutes.medecinHub;
    if (role == 'LABORANTIN') return AppRoutes.laborantinDashboard;
    if (role == 'BIOLOGISTE') return AppRoutes.laboratoireHub;
    if (role == 'COMPTABLE') return AppRoutes.comptabiliteHub;
    if (role == 'INFIRMIER') return AppRoutes.infirmerieHub;
    if (role == 'ADMIN' || role == 'SUPER_ADMIN') return AppRoutes.dashboard;
    if (await AuthService.isAuthenticated()) return AppRoutes.monEspace;
    return AppRoutes.accueil;
  }
}
