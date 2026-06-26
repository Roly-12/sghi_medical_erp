import 'package:flutter/material.dart';
import '../config/api_config.dart';
import 'api_service.dart';

/// Paramètres site — même source que `GET /api/parametres` (web `siteSettings`).
class SiteSettingsService extends ChangeNotifier {
  SiteSettingsService._();
  static final SiteSettingsService instance = SiteSettingsService._();

  Map<String, dynamic> _settings = {
    'nom_site': 'SGHI Medical',
    'couleur_primaire': '#0d5c52',
  };
  bool _loaded = false;

  Map<String, dynamic> get settings => Map.unmodifiable(_settings);
  bool get isLoaded => _loaded;

  String get nomSite => _settings['nom_site']?.toString() ?? 'SGHI Medical';
  String get emailContact => _settings['email_contact']?.toString() ?? '';
  String get telephoneContact => _settings['telephone_contact']?.toString() ?? '';
  String get adresseSiege => _settings['adresse_siege']?.toString() ?? 'Brazzaville, République du Congo';
  String get footerTexte => _settings['footer_texte']?.toString() ?? '';
  String? get logoUrl => resolveLogoUrl(_settings['logo_url']?.toString());

  Color get primaryColor {
    final hex = _settings['couleur_primaire']?.toString() ?? '#0d5c52';
    return _parseColor(hex);
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    try {
      _settings = await ApiService().getParametresSite();
      _loaded = true;
      notifyListeners();
    } catch (_) {
      _loaded = true;
    }
  }

  static String resolveLogoUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = ApiConfig.serverRoot;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  static Color _parseColor(String hex) {
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    if (h.length != 8) return const Color(0xFF0d5c52);
    return Color(int.parse(h, radix: 16));
  }
}
