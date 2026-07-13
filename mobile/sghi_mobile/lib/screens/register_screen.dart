import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/password_field.dart';
import '../widgets/setup_gate_listener.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with SetupGateRedirect {
  final _api = ApiService();
  final _nom = TextEditingController();
  final _prenom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    setState(() { _loading = true; _error = null; });
    final res = await _api.registerPatient({
      'nom': _nom.text,
      'prenom': _prenom.text,
      'telephone': _tel.text,
      'email': _email.text.trim().toLowerCase(),
      'password': _pass.text,
    });
    setState(() => _loading = false);
    if (res['success'] == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Compte créé — connectez-vous')),
      );
      Navigator.pushReplacementNamed(context, '/login');
    } else {
      setState(() => _error = res['error']?.toString() ?? 'Erreur inscription');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inscription patient')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
            ],
            TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom')),
            TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom')),
            TextField(controller: _tel, decoration: const InputDecoration(labelText: 'Téléphone')),
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email (unique)')),
            PasswordField(controller: _pass, labelText: 'Mot de passe'),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: Text(_loading ? 'Création...' : 'Créer mon compte'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
              child: const Text('Déjà inscrit ? Se connecter'),
            ),
          ],
        ),
      ),
    );
  }
}
