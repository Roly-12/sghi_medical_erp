import '../services/api_service.dart';

/// Équivalent `frontend/src/utils/setupGate.js`.
class SetupGateService {
  SetupGateService._();

  static bool? _cachedNeedsSetup;

  static void markSetupComplete() {
    _cachedNeedsSetup = false;
  }

  static void resetCache() {
    _cachedNeedsSetup = null;
  }

  /// true → rediriger vers `/installation`.
  static Future<bool> fetchNeedsSetup({bool force = false}) async {
    if (!force && _cachedNeedsSetup == false) return false;
    final needs = await getNeedsSetupWithRetry();
    _cachedNeedsSetup = needs;
    return needs;
  }

  /// Réveille Render (cold start) avant de décider si l'installation est requise.
  static Future<bool> getNeedsSetupWithRetry({int maxAttempts = 8}) async {
    final api = ApiService();
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        if (!await api.probeHealth()) {
          throw StateError('health check failed');
        }
        return await api.getNeedsSetup();
      } catch (_) {
        if (attempt < maxAttempts - 1) {
          final delayMs = (2000 * (1 << attempt)).clamp(2000, 15000);
          await Future<void>.delayed(Duration(milliseconds: delayMs));
        }
      }
    }
    throw StateError('setup status unreachable');
  }
}
