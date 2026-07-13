import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/setup_gate_service.dart';
import '../utils/app_auth.dart';
import '../widgets/password_field.dart';
import '../widgets/site_logo.dart';

/// Équivalent `FirstSetup.vue` — création super administrateur (PostgreSQL vide).
class InstallationScreen extends StatefulWidget {
  const InstallationScreen({super.key});

  @override
  State<InstallationScreen> createState() => _InstallationScreenState();
}

class _InstallationScreenState extends State<InstallationScreen> {
  final _api = ApiService();
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _loading = false;
  bool _checking = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _guard();
  }

  Future<void> _guard() async {
    try {
      final needs = await SetupGateService.fetchNeedsSetup(force: true);
      if (!mounted) return;
      if (!needs) {
        Navigator.pushReplacementNamed(context, AppRoutes.loginStaff);
        return;
      }
      setState(() => _checking = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Serveur indisponible. Réessayez dans un instant.';
      });
    }
  }

  Future<void> _submit() async {
    if (_pass.text != _pass2.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _api.bootstrapSetup(
      email: _email.text.trim(),
      password: _pass.text,
      nom: _nom.text.trim(),
      prenom: _prenom.text.trim(),
    );
    if (!mounted) return;
    if (res['success'] == true || res['access_token'] != null) {
      SetupGateService.markSetupComplete();
      await AuthService.saveSession(res);
      final home = await AppAuth.getHomeRoute();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, home);
      return;
    }
    setState(() {
      _loading = false;
      _error = res['error']?.toString() ?? 'Impossible de créer le compte.';
    });
  }

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SiteLogo(size: 72, variant: 'light'),
                      const SizedBox(height: 16),
                      const Text(
                        'Première installation',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Créez le super administrateur pour démarrer SGHI Medical.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 20),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            children: [
                              Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                              if (_error!.contains('indisponible'))
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _checking = true;
                                      _error = null;
                                    });
                                    _guard();
                                  },
                                  child: const Text('Réessayer'),
                                ),
                            ],
                          ),
                        ),
                      TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom', border: OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom', border: OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email (identifiant)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 10),
                      PasswordField(controller: _pass, labelText: 'Mot de passe (8 car. min.)'),
                      const SizedBox(height: 10),
                      PasswordField(controller: _pass2, labelText: 'Confirmer le mot de passe'),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _loading ? null : _submit,
                          child: Text(_loading ? 'Création…' : 'Créer le super administrateur'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
