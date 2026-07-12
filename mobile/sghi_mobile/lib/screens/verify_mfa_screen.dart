import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../utils/app_auth.dart';

/// Équivalent `VerifyMFA.vue` — code MFA après login patient ou staff.
class VerifyMfaScreen extends StatefulWidget {
  const VerifyMfaScreen({super.key, this.redirectRoute, this.staffFlow = false});

  final String? redirectRoute;
  final bool staffFlow;

  @override
  State<VerifyMfaScreen> createState() => _VerifyMfaScreenState();
}

class _VerifyMfaScreenState extends State<VerifyMfaScreen> {
  final _api = ApiService();
  final _code = TextEditingController();
  String? _email;
  String? _redirectRoute;
  bool _staffFlow = false;
  bool _loading = false;
  bool _resendLoading = false;
  String? _error;
  String? _info;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _redirectRoute ??= args['redirect']?.toString();
      _staffFlow = args['staff'] == true || widget.staffFlow;
    }
  }

  @override
  void initState() {
    super.initState();
    _redirectRoute = widget.redirectRoute;
    _staffFlow = widget.staffFlow;
    _code.addListener(_onCodeChanged);
    _loadEmail();
  }

  void _onCodeChanged() => setState(() {});

  bool get _canSubmit => !_loading && _code.text.trim().length >= 6;

  Future<void> _loadEmail() async {
    final email = await AuthService.getMfaEmail();
    if (!mounted) return;
    if (email == null || email.isEmpty) {
      Navigator.pushReplacementNamed(
        context,
        _staffFlow ? AppRoutes.loginStaff : AppRoutes.login,
      );
      return;
    }
    setState(() => _email = email);
  }

  Future<void> _finishLogin(Map<String, dynamic> response) async {
    await AuthService.saveSession(response);
    await AuthService.clearMfaEmail();
    if (_staffFlow) {
      final popup = response['credentials_popup'];
      if (popup is Map && mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(popup['title']?.toString() ?? 'Vos identifiants'),
            content: Text(
              'Identifiant : ${popup['username'] ?? ''}\n'
              '${popup['password'] != null ? 'Mot de passe : ${popup['password']}' : ''}',
            ),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('J\'ai noté'))],
          ),
        );
        try {
          await _api.ackCredentialsPopup();
        } catch (_) {}
      }
    }
    if (!mounted) return;
    final dest = _redirectRoute ?? widget.redirectRoute ?? await AppAuth.getHomeRoute();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, dest);
  }

  Future<void> _verify() async {
    final email = _email;
    if (email == null || email.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    final res = await _api.verifyMFA(email, _code.text.trim());
    if (!mounted) return;
    if (res['success'] == true && res['access_token'] != null) {
      await _finishLogin(res);
      return;
    }
    setState(() {
      _loading = false;
      _error = res['error']?.toString() ?? 'Code invalide';
    });
  }

  Future<void> _resend() async {
    final email = _email;
    if (email == null) return;
    setState(() {
      _resendLoading = true;
      _error = null;
    });
    final res = await _api.resendMFA(email);
    setState(() {
      _resendLoading = false;
      if (res['success'] == true) {
        _info = 'Nouveau code envoyé par email';
        _code.clear();
      } else {
        _error = res['error']?.toString() ?? 'Impossible de renvoyer le code';
      }
    });
  }

  @override
  void dispose() {
    _code.removeListener(_onCodeChanged);
    _code.dispose();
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
                      const Icon(Icons.mark_email_read, size: 48, color: Colors.teal),
                      const SizedBox(height: 12),
                      const Text('Vérification MFA', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      if (_email != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('Code envoyé à\n$_email', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                        ),
                      const SizedBox(height: 20),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                        ),
                      if (_info != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_info!, style: TextStyle(color: Colors.teal.shade700), textAlign: TextAlign.center),
                        ),
                      TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          if (_canSubmit) _verify();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Code à 6 chiffres',
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _canSubmit ? _verify : null,
                          child: Text(_loading ? 'Vérification…' : 'Valider le code'),
                        ),
                      ),
                      TextButton(
                        onPressed: _resendLoading ? null : _resend,
                        child: Text(_resendLoading ? 'Envoi…' : 'Renvoyer le code'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                        child: const Text('← Connexion patient'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.loginStaff),
                        child: const Text('← Connexion staff'),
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
