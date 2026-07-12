import 'package:flutter/material.dart';
import 'storage_service.dart';

/// Préférence mode sombre — persistée en SQLite et appliquée via [MaterialApp.themeMode].
class ThemeSettingsService extends ChangeNotifier {
  ThemeSettingsService._();
  static final ThemeSettingsService instance = ThemeSettingsService._();

  final _storage = StorageService();
  bool _darkMode = false;

  bool get darkMode => _darkMode;
  ThemeMode get themeMode => _darkMode ? ThemeMode.dark : ThemeMode.light;

  Future<void> load() async {
    try {
      final settings = await _storage.getSettings();
      _darkMode = settings['darkMode'] == true;
    } catch (_) {
      _darkMode = false;
    }
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    if (_darkMode == value) return;
    _darkMode = value;
    notifyListeners();
    final settings = await _storage.getSettings();
    settings['darkMode'] = value;
    await _storage.saveSettings(settings);
  }
}
