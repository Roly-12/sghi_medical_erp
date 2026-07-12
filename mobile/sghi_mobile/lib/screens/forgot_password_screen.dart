import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../widgets/site_logo.dart';

/// Équivalent `ForgotPassword.vue` — espace patient.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _api = ApiService();
  final _username = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _success;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
      _success = null;
    });
    final res = await _api.forgotPassword(_username.text.trim());
    setState(() {
      _loading = false;
      if (res['success'] == false && res['error'] != null) {
        _error = res['error']?.toString();
      } else {
        _success = res['message']?.toString() ?? 'Si le compte existe, un email a été envoyé.';
      }
    });
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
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
                      const Text('Mot de passe oublié', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      const Text('Espace patient — réinitialisation par email', style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 20),
                      if (_success != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                          child: Text(_success!, style: TextStyle(color: Colors.green.shade800)),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                        ),
                      if (_success == null) ...[
                        TextField(
                          controller: _username,
                          decoration: const InputDecoration(
                            labelText: 'Email ou identifiant patient',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: Text(_loading ? 'Envoi…' : 'Recevoir le lien par email'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                        child: const Text('← Retour connexion patient'),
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
