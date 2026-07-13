import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/app_auth.dart';
import '../widgets/site_logo.dart';
import '../widgets/password_field.dart';
import '../widgets/setup_gate_listener.dart';

/// Connexion personnel CHU — MFA par email (comme le frontend web).
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> with SetupGateRedirect {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  String? _info;

  Future<void> _finishLogin(Map<String, dynamic> response) async {
    await AuthService.saveSession(response);
    if (!mounted) return;
    final popup = response['credentials_popup'];
    if (popup is Map) {
      await _showCredentialsPopup(Map<String, dynamic>.from(popup));
      try {
        await _api.ackCredentialsPopup();
      } catch (_) {}
    }
    if (!mounted) return;
    final homeRoute = await AppAuth.getHomeRoute();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, homeRoute);
  }

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final response = await _api.login(
        _usernameController.text.trim(),
        _passwordController.text,
        staff: true,
      );
      if (response['success'] == true) {
        if (response['mfa_required'] == true) {
          final email = response['email']?.toString().trim().toLowerCase();
          if (email != null && email.isNotEmpty) {
            await AuthService.saveMfaEmail(email);
          }
          if (!mounted) return;
          Navigator.pushNamed(context, AppRoutes.verifyMfa, arguments: {'staff': true});
          setState(() => _loading = false);
        } else {
          await _finishLogin(response);
        }
      } else {
        setState(() {
          _error = response['error']?.toString() ?? 'Identifiants invalides';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Erreur de connexion au serveur';
        _loading = false;
      });
    }
  }

  Future<void> _forgotPassword() async {
    Navigator.pushNamed(context, AppRoutes.forgotPassword);
  }

  Future<void> _showCredentialsPopup(Map<String, dynamic> popup) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(popup['title']?.toString() ?? 'Vos identifiants'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Identifiant : ${popup['username'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
            if (popup['password'] != null && popup['password'].toString().isNotEmpty)
              Text('Mot de passe : ${popup['password']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            if (popup['message'] != null) ...[
              const SizedBox(height: 12),
              Text(popup['message'].toString()),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('J\'ai noté'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                        'Connexion staff',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Vérification MFA par email',
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _usernameController,
                        decoration: const InputDecoration(
                          labelText: 'Identifiant (email)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PasswordField(
                        controller: _passwordController,
                        onSubmitted: (_) => _login(),
                        labelText: 'Mot de passe',
                        border: const OutlineInputBorder(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 12),
                        Text(_info!, style: TextStyle(color: Colors.blue.shade800), textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _loading ? null : _login,
                          child: Text(_loading ? 'Connexion…' : 'Se connecter', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      TextButton(onPressed: _loading ? null : _forgotPassword, child: const Text('Mot de passe oublié ?')),
                      TextButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                        child: const Text('← Connexion patient'),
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
