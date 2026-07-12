import 'api_service.dart';
import 'auth_service.dart';
import 'site_settings_service.dart';
import '../utils/staff_menu.dart';

/// Profil affiché en en-tête des hubs (photo, nom, badge rôle).
class HubUserContext {
  const HubUserContext({this.displayName, this.photoUrl, this.roleBadge});

  final String? displayName;
  final String? photoUrl;
  final String? roleBadge;

  static Future<HubUserContext> load() async {
    final api = ApiService();
    String? name;
    String? photo;
    String? roleLabel;
    try {
      final me = await api.getMe();
      final nom = me['nom']?.toString() ?? '';
      final prenom = me['prenom']?.toString() ?? '';
      name = '$prenom $nom'.trim();
      if (name.isEmpty) name = me['username']?.toString();
      final raw = me['photo']?.toString();
      photo = SiteSettingsService.resolveLogoUrl(raw);
      if (photo.isEmpty) photo = null;
      roleLabel = staffRoleLabel(me['role']?.toString());
    } catch (_) {
      name = await AuthService.getDisplayName();
      roleLabel = staffRoleLabel(await AuthService.getRole());
    }
    return HubUserContext(displayName: name, photoUrl: photo, roleBadge: roleLabel);
  }
}
