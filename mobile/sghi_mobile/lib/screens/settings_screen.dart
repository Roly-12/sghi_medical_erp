// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';
import '../widgets/app_scaffold.dart';
import '../config/app_routes.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _storageService = StorageService();

  bool _notificationsEnabled = true;
  bool _darkModeEnabled = false;
  bool _offlineModeEnabled = false;
  String? _username;
  String? _role;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadUser();
  }

  Future<void> _loadUser() async {
    _username = await AuthService.getDisplayName();
    _role = await AuthService.getRole();
    if (mounted) setState(() {});
  }

  Future<void> _loadSettings() async {
    final settings = await _storageService.getSettings();
    setState(() {
      _notificationsEnabled = settings['notifications'] ?? true;
      _darkModeEnabled = settings['darkMode'] ?? false;
      _offlineModeEnabled = settings['offlineMode'] ?? false;
    });
  }

  Future<void> _saveSettings() async {
    await _storageService.saveSettings({
      'notifications': _notificationsEnabled,
      'darkMode': _darkModeEnabled,
      'offlineMode': _offlineModeEnabled,
    });
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.accueil);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Paramètres',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        child: Text(
                          _username?.substring(0, 1).toUpperCase() ?? 'U',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _username ?? 'Utilisateur',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              _role ?? 'Rôle inconnu',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Préférences',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              title: const Text('Notifications'),
              subtitle: const Text('Recevoir les notifications push'),
              value: _notificationsEnabled,
              onChanged: (value) {
                setState(() => _notificationsEnabled = value);
                _saveSettings();
              },
            ),
          ),
          Card(
            child: SwitchListTile(
              title: const Text('Mode sombre'),
              subtitle: const Text('Activer le thème sombre'),
              value: _darkModeEnabled,
              onChanged: (value) {
                setState(() => _darkModeEnabled = value);
                _saveSettings();
              },
            ),
          ),
          Card(
            child: SwitchListTile(
              title: const Text('Mode hors ligne'),
              subtitle: const Text('Permettre l\'utilisation hors ligne'),
              value: _offlineModeEnabled,
              onChanged: (value) {
                setState(() => _offlineModeEnabled = value);
                _saveSettings();
              },
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Données',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Télécharger les données hors ligne'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                // TODO: Implement offline data download
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Effacer le cache'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () async {
                await _storageService.clearCache();
                if (!mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Cache effacé')));
              },
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'À propos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info),
              title: const Text('Version de l\'application'),
              subtitle: const Text('1.0.0'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.contact_mail),
              title: const Text('Contact support'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pushNamed(context, AppRoutes.contact);
              },
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Déconnexion',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Déconnexion'),
                    content: const Text(
                      'Voulez-vous vraiment vous déconnecter?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Annuler'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _logout();
                        },
                        child: const Text(
                          'Déconnecter',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
