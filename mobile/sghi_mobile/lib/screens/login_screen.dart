import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/app_auth.dart';
import '../services/site_settings_service.dart';
import '../widgets/site_logo.dart';
import '../widgets/password_field.dart';
import '../widgets/setup_gate_listener.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.redirectRoute});

  final String? redirectRoute;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SetupGateRedirect {
  @override
  void initState() {
    super.initState();
    SiteSettingsService.instance.load();
  }

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storageService = StorageService();
  final _apiService = ApiService();

  bool _isLoading = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _apiService.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (response['success'] == true) {
        if (response['mfa_required'] == true) {
          final email = response['email']?.toString().trim().toLowerCase();
          if (email != null && email.isNotEmpty) {
            await AuthService.saveMfaEmail(email);
          }
          if (!mounted) return;
          Navigator.pushNamed(
            context,
            AppRoutes.verifyMfa,
            arguments: {'redirect': widget.redirectRoute},
          );
          setState(() => _isLoading = false);
        } else {
          await _onLoginSuccess(response);
        }
      } else {
        setState(() {
          _error = response['error']?.toString() ?? 'Identifiants invalides';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Erreur de connexion au serveur';
        _isLoading = false;
      });
    }
  }

  Future<void> _onLoginSuccess(Map<String, dynamic> response) async {
    await AuthService.saveSession(response);
    try {
      await _storageService.init();
      await _apiService.syncData();
    } catch (e) {
      debugPrint('[SGHI] Sync hors-ligne ignorée après connexion: $e');
    }

    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) {
        await _apiService.registerPushToken(fcmToken);
      }
    } catch (_) {}

    if (!mounted) return;
    final dest = widget.redirectRoute ?? await AppAuth.getHomeRoute();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, dest);
  }

  Future<void> _patientForgotPassword() async {
    Navigator.pushNamed(context, AppRoutes.forgotPassword);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.indigo.shade50, Colors.blue.shade50],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: SiteLogo(
                          size: 88,
                          variant: 'light',
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Connexion patient',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Vérification MFA par email',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        SiteSettingsService.instance.footerTexte.isNotEmpty
                            ? SiteSettingsService.instance.footerTexte
                            : 'Système Hospitalier Intégré — Brazzaville',
                        style: TextStyle(color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                      if (SiteSettingsService.instance.telephoneContact.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          SiteSettingsService.instance.telephoneContact,
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 32),
                      TextField(
                        controller: _usernameController,
                        decoration: InputDecoration(
                          labelText: 'Email ou identifiant',
                          prefixIcon: const Icon(Icons.person),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      PasswordField(
                        controller: _passwordController,
                        onSubmitted: (_) => _login(),
                        labelText: 'Mot de passe',
                        prefixIcon: const Icon(Icons.lock),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      const SizedBox(height: 24),
                      if (_error != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                          child: Text(_error!, style: TextStyle(color: Colors.red.shade700), textAlign: TextAlign.center),
                        ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _isLoading ? null : _login,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isLoading
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('Se connecter', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      TextButton(
                        onPressed: _isLoading ? null : _patientForgotPassword,
                        child: const Text('Mot de passe oublié ?'),
                      ),
                      TextButton(onPressed: () => Navigator.pushNamed(context, AppRoutes.register), child: const Text('Créer un compte patient')),
                      const Divider(height: 32),
                      TextButton.icon(
                        onPressed: () => Navigator.pushNamed(context, AppRoutes.loginStaff),
                        icon: const Icon(Icons.badge_outlined),
                        label: const Text('Connexion staff'),
                      ),
                      Text(
                        'Médecins, secrétaires, pharmacie…',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pushNamed(context, AppRoutes.aPropos),
                            child: const Text('À propos'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pushNamed(context, AppRoutes.contact),
                            child: const Text('Contact'),
                          ),
                        ],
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
