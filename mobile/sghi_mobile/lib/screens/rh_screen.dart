import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

/// RH — aligné sur `RhPlanning.vue`.
class RhScreen extends StatefulWidget {
  const RhScreen({super.key});

  @override
  State<RhScreen> createState() => _RhScreenState();
}

class _RhScreenState extends State<RhScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _personnel = [];
  List<Map<String, dynamic>> _planning = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([_api.getPersonnel(), _api.getPlanning()]);
      _personnel = r[0];
      _planning = r[1];
    } catch (_) {
      _personnel = [];
      _planning = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'RH — Personnel & planning',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Personnel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 8),
                          if (_personnel.isEmpty)
                            const Text('Aucun agent')
                          else
                            ..._personnel.map((p) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${p['nom'] ?? p['user'] ?? '—'} — ${p['poste'] ?? p['role'] ?? ''}',
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                      if (p['est_chef_equipe'] == true)
                                        const Text('Chef d\'équipe', style: TextStyle(color: Colors.indigo, fontSize: 11)),
                                      Text(p['service']?.toString() ?? 'Sans service', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                    ],
                                  ),
                                )),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Planning de garde', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 8),
                          if (_planning.isEmpty)
                            const Text('Aucune garde planifiée')
                          else
                            ..._planning.map((g) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${g['personnel'] ?? '—'} — ${g['service'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                      Text('${g['date_debut'] ?? ''} → ${g['date_fin'] ?? ''}', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                                    ],
                                  ),
                                )),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
