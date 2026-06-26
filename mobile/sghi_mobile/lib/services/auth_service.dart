import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
      final map = user as Map<String, dynamic>;
      await _storage.write(key: 'user_json', value: jsonEncode(map));
      final role = map['role']?.toString() ?? 'PATIENT';
      await _storage.write(key: 'user_role', value: role);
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

  static Future<void> logout() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'isAuthenticated');
    await _storage.delete(key: 'user');
    await _storage.delete(key: 'user_role');
    await _storage.delete(key: 'user_json');
  }
}
