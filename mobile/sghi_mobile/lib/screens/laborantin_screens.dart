import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class LaborantinDashboardScreen extends StatelessWidget {
  const LaborantinDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Tableau de bord laborantin',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _link(context, 'Échantillons', Icons.inventory_2, AppRoutes.laborantinSamples),
          _link(context, 'Saisie résultats', Icons.science, AppRoutes.laborantinResults),
          _link(context, 'Inventaire', Icons.biotech, AppRoutes.laborantinInventory),
        ],
      ),
    );
  }

  Widget _link(BuildContext context, String title, IconData icon, String route) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.pushNamed(context, route),
      ),
    );
  }
}

class LaborantinSamplesScreen extends StatefulWidget {
  const LaborantinSamplesScreen({super.key});

  @override
  State<LaborantinSamplesScreen> createState() => _LaborantinSamplesScreenState();
}

class _LaborantinSamplesScreenState extends State<LaborantinSamplesScreen> {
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
      _items = await _api.getLaborantinSamples();
    } catch (_) {
      _items = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Échantillons',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: _items.isEmpty ? 1 : _items.length,
                itemBuilder: (_, i) {
                  if (_items.isEmpty) return const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('Aucun échantillon')));
                  final item = _items[i];
                  return ListTile(
                    title: Text(item['patient']?.toString() ?? item['type_examen']?.toString() ?? 'Échantillon'),
                    subtitle: Text('${item['statut'] ?? ''}'),
                  );
                },
              ),
            ),
    );
  }
}

class LaborantinInventoryScreen extends StatelessWidget {
  const LaborantinInventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppScaffold(
      title: 'Inventaire laboratoire',
      variant: 'staff',
      body: Center(child: Text('Inventaire réactifs — synchronisé avec le frontend web')),
    );
  }
}

class LaborantinResultsScreen extends StatefulWidget {
  const LaborantinResultsScreen({super.key});

  @override
  State<LaborantinResultsScreen> createState() => _LaborantinResultsScreenState();
}

class _LaborantinResultsScreenState extends State<LaborantinResultsScreen> {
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
      _items = await _api.getExamensEnAttente();
    } catch (_) {
      _items = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Saisie résultats',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: _items.isEmpty ? 1 : _items.length,
                itemBuilder: (_, i) {
                  if (_items.isEmpty) return const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('Aucun examen en attente')));
                  final item = _items[i];
                  return ListTile(
                    title: Text(item['type_examen']?.toString() ?? 'Examen'),
                    subtitle: Text('${item['patient'] ?? ''} — ${item['statut'] ?? ''}'),
                  );
                },
              ),
            ),
    );
  }
}
