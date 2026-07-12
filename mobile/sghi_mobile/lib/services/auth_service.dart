import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/route_roles.dart';

class AuthService {
  static const _storage = FlutterSecureStorage();

  static const staffRoles = {
    'SUPER_ADMIN',
    'ADMIN',
    'SECRETAIRE',
    'MEDECIN',
    'INFIRMIER',
    'PHARMACIEN',
    'LABORANTIN',
    'BIOLOGISTE',
    'COMPTABLE',
  };

  static Future<void> saveSession(Map<String, dynamic> response) async {
    final token = response['access_token'] ?? response['token'];
    if (token != null) {
      await _storage.write(key: 'access_token', value: token.toString());
    }
    await _storage.write(key: 'isAuthenticated', value: 'true');

    final user = response['user'];
    if (user is Map) {
      final map = Map<String, dynamic>.from(user);
      await _storage.write(key: 'user_json', value: jsonEncode(map));
      var role = map['role']?.toString();
      if ((role == null || role.isEmpty) &&
          (map['is_patient'] == true || map['patient_id'] != null)) {
        role = 'PATIENT';
      }
      await _storage.write(key: 'user_role', value: role ?? 'PATIENT');
      await _storage.write(
        key: 'user',
        value:
            map['prenom']?.toString() ??
            map['username']?.toString() ??
            map['email']?.toString() ??
            '',
      );
    }
  }

  static Future<String?> getRole() => _storage.read(key: 'user_role');

  static Future<String?> getAccessToken() => _storage.read(key: 'access_token');

  static Future<void> saveMfaEmail(String email) async {
    await _storage.write(key: 'mfa_email', value: email.trim().toLowerCase());
  }

  static Future<String?> getMfaEmail() => _storage.read(key: 'mfa_email');

  static Future<void> clearMfaEmail() async {
    await _storage.delete(key: 'mfa_email');
  }

  static Future<String?> getDisplayName() => _storage.read(key: 'user');

  static Future<bool> isPatient() async {
    final role = await getRole();
    if (role == null || role.isEmpty) return true;
    return role == 'PATIENT' || !staffRoles.contains(role);
  }

  static Future<bool> isStaff() async {
    final role = await getRole();
    return role != null && staffRoles.contains(role);
  }

  static Future<bool> isAuthenticated() async {
    final v = await _storage.read(key: 'isAuthenticated');
    return v == 'true';
  }

  /// Équivalent `canAccessRoute` (frontend Vue).
  static Future<bool> canAccessRoute(String route) async {
    final roles = RouteRoles.allowedRoles(route);
    if (roles == null) return true;
    final role = await getRole();
    if (role == null) return roles.contains('PATIENT');
    if (role == 'SUPER_ADMIN') return true;
    return roles.contains(role);
  }

  static Future<void> logout() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'isAuthenticated');
    await _storage.delete(key: 'user');
    await _storage.delete(key: 'user_role');
    await _storage.delete(key: 'user_json');
    await _storage.delete(key: 'mfa_email');
  }
}
