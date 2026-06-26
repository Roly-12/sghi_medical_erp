import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/app_auth.dart';
import '../config/api_config.dart';
import '../services/site_settings_service.dart';
import '../widgets/site_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.redirectRoute});

  final String? redirectRoute;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  @override
  void initState() {
    super.initState();
    SiteSettingsService.instance.load();
  }

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _mfaController = TextEditingController();
  final _storageService = StorageService();
  final _apiService = ApiService();

  bool _isLoading = false;
  bool _showMFA = false;
  String? _error;
  String? _tempEmail;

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
          _tempEmail = response['email']?.toString().trim().toLowerCase();
          setState(() {
            _showMFA = true;
            _isLoading = false;
            _error = null;
          });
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

  Future<void> _verifyMFA(String code) async {
    final email = (_tempEmail ?? '').trim().toLowerCase();
    if (email.isEmpty) {
      setState(() => _error = 'Session MFA perdue — reconnectez-vous.');
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _apiService.verifyMFA(email, code);

      if (response['success'] == true && response['access_token'] != null) {
        await _onLoginSuccess(response);
      } else {
        setState(() {
          _error = response['error']?.toString() ?? 'Code invalide ou expiré';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Erreur de vérification : $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _patientForgotPassword() async {
    final id = _usernameController.text.trim();
    if (id.isEmpty) {
      setState(() => _error = 'Saisissez votre email patient d\'abord');
      return;
    }
    setState(() => _isLoading = true);
    final res = await _apiService.forgotPassword(id);
    setState(() {
      _isLoading = false;
      _error = null;
    });
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mot de passe oublié'),
        content: Text(res['message']?.toString() ?? 'Demande envoyée.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _resendMfaCode() async {
    final email = (_tempEmail ?? '').trim().toLowerCase();
    if (email.isEmpty) return;
    setState(() => _isLoading = true);
    final res = await _apiService.resendMFA(email);
    setState(() {
      _isLoading = false;
      if (res['success'] == true) {
        _error = null;
        _mfaController.clear();
      } else {
        _error = res['error']?.toString() ?? 'Impossible de renvoyer le code';
      }
    });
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
                      if (!_showMFA) ...[
                        TextField(
                          controller: _usernameController,
                          decoration: InputDecoration(
                            labelText: 'Email ou identifiant',
                            prefixIcon: const Icon(Icons.person),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          onSubmitted: (_) => _login(),
                          decoration: InputDecoration(
                            labelText: 'Mot de passe',
                            prefixIcon: const Icon(Icons.lock),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ] else ...[
                        const Text('Code MFA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text('Un code a été envoyé à $_tempEmail', style: TextStyle(color: Colors.grey.shade600), textAlign: TextAlign.center),
                        const SizedBox(height: 6),
                        Text(
                          'En développement, le code s\'affiche aussi dans le terminal Django ([SGHI MFA]).',
                          style: TextStyle(color: Colors.grey, fontSize: 11),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _mfaController,
                          onSubmitted: _verifyMFA,
                          decoration: InputDecoration(
                            labelText: 'Code à 6 chiffres',
                            prefixIcon: const Icon(Icons.pin),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          style: const TextStyle(fontSize: 24, letterSpacing: 4),
                          textAlign: TextAlign.center,
                          maxLength: 6,
                        ),
                      ],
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
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : (!_showMFA ? _login : () => _verifyMFA(_mfaController.text)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SiteSettingsService.instance.primaryColor,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isLoading
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : Text(!_showMFA ? 'Se connecter' : 'Vérifier'),
                        ),
                      ),
                      if (_showMFA)
                        TextButton(onPressed: _isLoading ? null : _resendMfaCode, child: const Text('Renvoyer le code')),
                      if (!_showMFA) ...[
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
                      ],
                      const SizedBox(height: 16),
                      Text(
                        'API : ${ApiConfig.baseUrl}',
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                        textAlign: TextAlign.center,
                      ),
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
