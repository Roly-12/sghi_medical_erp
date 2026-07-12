import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Création / édition patient — aligné sur `Patients.vue` + API PostgreSQL.
class PatientFormScreen extends StatefulWidget {
  const PatientFormScreen({super.key});

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  final _api = ApiService();
  final _nom = TextEditingController();
  final _prenom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  int? _patientId;
  int? _version;
  bool _loading = false;
  bool _initialized = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _patientId = parseId(args['id'] ?? args['patient_id']);
      _version = parseId(args['version']);
      _nom.text = args['nom']?.toString() ?? '';
      _prenom.text = args['prenom']?.toString() ?? '';
      _tel.text = args['telephone']?.toString() ?? '';
      _email.text = args['email']?.toString() ?? '';
    }
    _initialized = true;
  }

  bool get _isEdit => _patientId != null;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final payload = {
      'nom': _nom.text.trim(),
      'prenom': _prenom.text.trim(),
      'telephone': _tel.text.trim(),
      'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
    };
    Map<String, dynamic> res;
    if (_isEdit) {
      res = await _api.updatePatient(_patientId!, payload, version: _version);
    } else {
      res = await _api.createPatient(payload);
    }
    if (!mounted) return;
    if (res['success'] == true || res['id'] != null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _loading = false;
      _error = res['error']?.toString() ?? 'Enregistrement impossible';
    });
  }

  @override
  void dispose() {
    _nom.dispose();
    _prenom.dispose();
    _tel.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: _isEdit ? 'Modifier patient' : 'Nouveau patient',
      variant: 'staff',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom *', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom *', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(
              controller: _tel,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Téléphone *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email (optionnel)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: Text(_loading ? 'Enregistrement…' : (_isEdit ? 'Enregistrer' : 'Créer le patient')),
            ),
          ],
        ),
      ),
    );
  }
}
