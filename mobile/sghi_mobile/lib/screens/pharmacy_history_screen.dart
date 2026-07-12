import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

/// Historique mouvements — aligné sur `PharmacyHistory.vue`.
class PharmacyHistoryScreen extends StatefulWidget {
  const PharmacyHistoryScreen({super.key});

  @override
  State<PharmacyHistoryScreen> createState() => _PharmacyHistoryScreenState();
}

class _PharmacyHistoryScreenState extends State<PharmacyHistoryScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _movements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _movements = await _api.getPharmacyMovements();
    } catch (_) {
      _movements = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Historique pharmacie',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _movements.isEmpty
                  ? ListView(children: const [SizedBox(height: 80), Center(child: Text('Aucun mouvement'))])
                  : ListView.builder(
                      itemCount: _movements.length,
                      itemBuilder: (_, i) {
                        final m = _movements[i];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: ListTile(
                            title: Text(m['produit']?.toString() ?? m['produit_nom']?.toString() ?? '—'),
                            subtitle: Text(
                              '${m['created_at'] ?? m['date'] ?? ''}\n'
                              '${m['type_mouvement'] ?? m['type']} · Qté ${m['quantite']} · ${m['motif'] ?? ''}\n'
                              '${m['utilisateur'] ?? m['user'] ?? ''}',
                            ),
                            isThreeLine: true,
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
