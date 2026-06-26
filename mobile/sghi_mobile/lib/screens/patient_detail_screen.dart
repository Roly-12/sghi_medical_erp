import 'package:flutter/material.dart';
import '../services/api_service.dart';

class PatientDetailScreen extends StatefulWidget {
  const PatientDetailScreen({super.key});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  final _api = ApiService();
  Map<String, dynamic>? _patient;
  bool _loading = true;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = ModalRoute.of(context)?.settings.arguments as String?;
    if (id != null && _patient == null && _loading) {
      _load(id);
    }
  }

  Future<void> _load(String idOrUuid) async {
    try {
      final data = idOrUuid.contains('-')
          ? await _api.getPatientByUuid(idOrUuid)
          : await _api.getPatientById(idOrUuid);
      setState(() {
        _patient = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Patient introuvable';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dossier patient'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: Colors.indigo.shade100,
                        child: Text(
                          '${(_patient!['prenom']?.toString() ?? '')[0]}${(_patient!['nom']?.toString() ?? '')[0]}'.toUpperCase(),
                          style: const TextStyle(fontSize: 24, color: Colors.indigo),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${_patient!['prenom'] ?? ''} ${_patient!['nom'] ?? ''}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      _row(Icons.phone, _patient!['telephone']?.toString() ?? '—'),
                      _row(Icons.email, _patient!['email']?.toString() ?? '—'),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          '/lab',
                          arguments: _patient!['id'],
                        ),
                        icon: const Icon(Icons.science),
                        label: const Text('Examens laboratoire'),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );
}
