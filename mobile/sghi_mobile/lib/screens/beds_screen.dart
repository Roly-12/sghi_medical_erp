import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/share_service.dart';
import '../utils/parse_id.dart';
import '../widgets/sghi_app_bar.dart';
import '../navigation/app_drawer.dart';

class BedsScreen extends StatefulWidget {
  const BedsScreen({super.key});

  @override
  State<BedsScreen> createState() => _BedsScreenState();
}

class _BedsScreenState extends State<BedsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _lits = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final lits = await _api.getLits();
      setState(() {
        _lits = lits;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: SghiAppBar(title: 'Gestion des lits', showThemeToggle: false),
        drawer: const AppDrawer(variant: 'staff'),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: SghiAppBar(title: 'Gestion des lits'),
      drawer: const AppDrawer(variant: 'staff'),
      body: _lits.isEmpty
          ? const Center(child: Text('Aucun lit'))
          : ListView.builder(
              itemCount: _lits.length,
              itemBuilder: (context, index) {
                final lit = _lits[index];
                final occupe = lit['occupe'] == true;
                return Card(
                  margin: const EdgeInsets.all(8),
                  child: ListTile(
                    leading: Icon(
                      occupe ? Icons.bed : Icons.hotel,
                      color: occupe ? Colors.red : Colors.green,
                    ),
                    title: Text('Lit ${lit['numero']}'),
                    subtitle: Text('${lit['service']} — Ch. ${lit['chambre']}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (occupe)
                          IconButton(
                            icon: const Icon(Icons.logout, color: Colors.orange),
                            tooltip: 'Libérer',
                            onPressed: () async {
                              await _api.libererLit(parseIdOrThrow(lit['id']));
                              _load();
                            },
                          )
                        else
                          IconButton(
                            icon: const Icon(Icons.login, color: Colors.green),
                            tooltip: 'Occuper',
                            onPressed: () async {
                              await _api.occuperLit(parseIdOrThrow(lit['id']));
                              _load();
                            },
                          ),
                        if (occupe)
                          IconButton(
                            icon: const Icon(Icons.share, color: Colors.green),
                            onPressed: () => ShareService.shareLocationViaWhatsApp(
                              salleNom: lit['service']?.toString() ?? 'Service',
                              batiment: 'SGHI',
                              etage: 'RDC',
                              salleNumero: lit['chambre']?.toString(),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
