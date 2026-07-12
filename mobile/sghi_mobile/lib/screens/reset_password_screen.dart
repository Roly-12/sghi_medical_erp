import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../widgets/password_field.dart';
import '../widgets/site_logo.dart';

/// Équivalent `ResetPassword.vue` — token passé en argument `{token: '...'}`.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _api = ApiService();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  String? _token;
  bool _loading = false;
  String? _error;
  String? _success;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_token != null) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['token'] != null) {
      _token = args['token'].toString();
    } else if (args is String && args.isNotEmpty) {
      _token = args;
    }
  }

  Future<void> _submit() async {
    if (_token == null || _token!.isEmpty) {
      setState(() => _error = 'Lien invalide — demandez un nouveau lien.');
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _api.resetPassword(_token!, _pass.text);
    setState(() {
      _loading = false;
      if (res['success'] == false) {
        _error = res['error']?.toString() ?? 'Lien invalide ou expiré';
      } else {
        _success = res['message']?.toString() ?? 'Mot de passe mis à jour.';
      }
    });
  }

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invalid = _token == null || _token!.isEmpty;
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
                      const Text('Nouveau mot de passe', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      if (invalid)
                        const Text('Lien invalide — demandez un nouveau lien depuis la connexion patient.', style: TextStyle(color: Colors.red)),
                      if (_success != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                          child: Text(_success!, style: TextStyle(color: Colors.green.shade800)),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                          child: const Text('Se connecter'),
                        ),
                      ],
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                        ),
                      if (!invalid && _success == null) ...[
                        PasswordField(controller: _pass, labelText: 'Nouveau mot de passe'),
                        const SizedBox(height: 10),
                        PasswordField(controller: _confirm, labelText: 'Confirmer'),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: Text(_loading ? 'Enregistrement…' : 'Enregistrer'),
                          ),
                        ),
                      ],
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
