import 'package:flutter/foundation.dart';

/// URL API unique — alignée sur le backend PostgreSQL `/api/v1/`.
class ApiConfig {
  ApiConfig._();

  /// IP LAN du PC (ipconfig) — utilisée sur téléphone physique si pas de --dart-define.
  /// Ex. : flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
  static const String lanHost = String.fromEnvironment(
    'API_LAN_HOST',
    defaultValue: '192.168.1.75',
  );

  static String get baseUrl {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) {
      return _normalize(fromEnv);
    }
    if (kIsWeb) {
      return _normalize('http://127.0.0.1:8000/api/v1');
    }
    if (kReleaseMode) {
      return _normalize('https://sghi-medical-erp.onrender.com/api/v1');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        // Émulateur Android : 10.0.2.2. Téléphone physique : définir API_BASE_URL explicitement.
        return _normalize('http://10.0.2.2:8000/api/v1');
      case TargetPlatform.iOS:
        return _normalize('http://127.0.0.1:8000/api/v1');
      default:
        return _normalize('http://$lanHost:8000/api/v1');
    }
  }

  static String get serverRoot {
    final u = baseUrl;
    if (u.endsWith('/api/v1')) {
      return u.substring(0, u.length - '/api/v1'.length);
    }
    return u.replaceAll(RegExp(r'/api/v1/?$'), '');
  }

  static String normalize(String raw) => _normalize(raw);

  static String _normalize(String raw) {
    var u = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (u.endsWith('/api/v1')) return u;
    if (u.endsWith('/api')) return '$u/v1';
    if (!u.contains('/api/v1')) return '$u/api/v1';
    return u;
  }

  static String get helpMessage =>
      'Vérifiez votre connexion réseau ou contactez l\'administrateur.';
}
