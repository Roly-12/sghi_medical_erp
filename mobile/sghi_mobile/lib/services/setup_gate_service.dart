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
  static Future<bool> fetchNeedsSetup() async {
    if (_cachedNeedsSetup == false) return false;
    try {
      final needs = await ApiService().getNeedsSetup();
      _cachedNeedsSetup = needs;
      return needs;
    } catch (_) {
      _cachedNeedsSetup = false;
      return false;
    }
  }
}
