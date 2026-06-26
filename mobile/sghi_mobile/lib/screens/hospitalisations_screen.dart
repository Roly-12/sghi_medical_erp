import 'package:flutter/material.dart';
import '../services/api_service.dart';

class HospitalisationsScreen extends StatefulWidget {
  const HospitalisationsScreen({super.key});

  @override
  State<HospitalisationsScreen> createState() => _HospitalisationsScreenState();
}

class _HospitalisationsScreenState extends State<HospitalisationsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await _api.getHospitalisations();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hospitalisations')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final h = _items[i];
                final active = h['statut']?.toString() == 'ACTIVE';
                return ListTile(
                  title: Text(h['patient']?.toString() ?? ''),
                  subtitle: Text('${h['lit']} — ${h['statut']}'),
                  trailing: active
                      ? IconButton(
                          icon: const Icon(Icons.exit_to_app, color: Colors.orange),
                          tooltip: 'Sortie patient',
                          onPressed: () async {
                            await _api.sortieHospitalisation(h['id'] as int);
                            _load();
                          },
                        )
                      : Text(h['medecin']?.toString() ?? ''),
                );
              },
            ),
    );
  }
}
