import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/hub_user_context.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `LaborantinDashboard.vue` (page d'accueil laborantin).
class LaborantinDashboardScreen extends StatefulWidget {
  const LaborantinDashboardScreen({super.key});

  @override
  State<LaborantinDashboardScreen> createState() => _LaborantinDashboardScreenState();
}

class _LaborantinDashboardScreenState extends State<LaborantinDashboardScreen> {
  final _api = ApiService();
  HubUserContext? _user;
  Map<String, dynamic> _kpis = {};
  List<Map<String, dynamic>> _urgent = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await HubUserContext.load();
    try {
      final results = await Future.wait([
        _api.getLaborantinKPIs(),
        _api.getUrgentValidations(),
        _api.getRecentLaboratoryOrders(limit: 10),
      ]);
      _kpis = results[0] as Map<String, dynamic>;
      _urgent = results[1] as List<Map<String, dynamic>>;
      _orders = results[2] as List<Map<String, dynamic>>;
    } catch (_) {
      _kpis = {};
      _urgent = [];
      _orders = [];
    }
    if (mounted) {
      setState(() {
        _user = user;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Tableau de bord laborantin',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Tableau de bord — Laborantin',
        subtitle: 'SGHI — Cluster Laboratoire Central · Instruments opérationnels',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Total commandes', '${_kpis['total_orders'] ?? 0}'),
          HubStatItem('Échantillons en attente', '${_kpis['pending_samples'] ?? _kpis['en_attente'] ?? 0}', accent: Colors.amber.shade700),
          HubStatItem('Résultats à valider', '${_kpis['results_to_validate'] ?? 0}', accent: Colors.purple),
          HubStatItem('Alertes urgentes', '${_kpis['urgent_alerts'] ?? 0}', accent: Colors.red),
        ],
        extraSections: [
          HubListSection(
            title: 'Validations urgentes',
            emptyText: 'Aucun item urgent',
            items: _urgent.take(5).toList(),
            itemBuilder: (_, raw) {
              final u = raw as Map<String, dynamic>;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(u['patient_name']?.toString() ?? '—'),
                subtitle: Text('${u['test_name'] ?? ''} · ${u['priority'] ?? ''}'),
                trailing: Text('${u['elapsed_time_minutes'] ?? '—'} min', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
              );
            },
          ),
          HubListSection(
            title: 'Commandes récentes',
            emptyText: 'Aucune commande laboratoire',
            items: _orders.take(5).toList(),
            itemBuilder: (_, raw) {
              final o = raw as Map<String, dynamic>;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(o['patient_name']?.toString() ?? '—'),
                subtitle: Text('${o['assay'] ?? ''} · ${o['status'] ?? ''}'),
                trailing: Text('${o['tat_minutes'] ?? '—'} min'),
              );
            },
          ),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.laborantinHub, icon: Icons.hub, title: 'Hub laborantin', desc: 'Vue modules laboratoire.'),
          HubQuickLink(route: AppRoutes.laborantinSamples, icon: Icons.inventory_2, title: 'Échantillons', desc: 'File d\'attente.'),
          HubQuickLink(route: AppRoutes.laborantinResults, icon: Icons.science, title: 'Saisie résultats', desc: 'Entrer les résultats.'),
          HubQuickLink(route: AppRoutes.laborantinInventory, icon: Icons.biotech, title: 'Inventaire', desc: 'Réactifs et consommables.'),
        ],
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
                  final id = parseId(item['id']);
                  final sampleId = parseId(item['sample_id'] ?? item['id']);
                  final statut = item['statut']?.toString() ?? '';
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: ListTile(
                      title: Text(item['patient']?.toString() ?? item['type_examen']?.toString() ?? 'Échantillon'),
                      subtitle: Text('$statut · ${item['type_examen'] ?? ''}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (statut == 'PRESCRIT' && id != null)
                            FilledButton.tonal(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await _api.addPrelevement(id);
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(content: Text('Prélèvement enregistré')),
                                  );
                                  _load();
                                } catch (_) {
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(content: Text('Prélèvement impossible')),
                                  );
                                }
                              },
                              child: const Text('Prélèvement'),
                            ),
                          if (sampleId != null)
                            IconButton(
                              icon: const Icon(Icons.assignment_ind, color: Colors.indigo),
                              tooltip: 'Assigner',
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await _api.assignSample(sampleId);
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(content: Text('Échantillon assigné')),
                                  );
                                  _load();
                                } catch (_) {
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(content: Text('Assignation impossible')),
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class LaborantinInventoryScreen extends StatefulWidget {
  const LaborantinInventoryScreen({super.key});

  @override
  State<LaborantinInventoryScreen> createState() => _LaborantinInventoryScreenState();
}

class _LaborantinInventoryScreenState extends State<LaborantinInventoryScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _stats = {};
  String _category = 'Tous';
  bool _loading = true;

  static const _categories = ['Tous', 'Réactifs', 'Consommables', 'Tubes', 'Général'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getPharmacyProducts(),
        _api.getPharmacyProductsStats(),
      ]);
      _items = results[0] as List<Map<String, dynamic>>;
      _stats = results[1] as Map<String, dynamic>;
    } catch (_) {
      _items = [];
      _stats = {};
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_category == 'Tous') return _items;
    return _items.where((i) => (i['categorie']?.toString() ?? 'Général') == _category).toList();
  }

  @override
  Widget build(BuildContext context) {
    final critical = (_stats['critiques'] as num?)?.toInt() ?? 0;
    return AppScaffold(
      title: 'Inventaire laboratoire',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.6,
                    children: [
                      _statTile('Total articles', '${_stats['total'] ?? _items.length}'),
                      _statTile('Stock critique', '$critical', color: Colors.red),
                      _statTile('Péremption proche', '${_filtered.where((i) => _isExpired(i['date_peremption']?.toString())).length}', color: Colors.amber.shade800),
                      _statTile('Commandes actives', '0'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: _categories
                        .map(
                          (c) => FilterChip(
                            label: Text(c),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  if (_filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('Aucun article trouvé')),
                    )
                  else
                    ..._filtered.map((item) {
                      final stock = (item['quantite_stock'] as num?)?.toInt() ?? 0;
                      final seuil = (item['seuil_alerte'] as num?)?.toInt() ?? 1;
                      final max = seuil * 2;
                      final progress = max > 0 ? (stock / max).clamp(0.0, 1.0) : 0.0;
                      final critique = item['est_critique'] == true;
                      return Card(
                        child: ListTile(
                          title: Text(item['nom']?.toString() ?? 'Article'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Lot: ${item['lot'] ?? '—'} · Péremption: ${item['date_peremption'] ?? '—'}'),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(value: progress),
                              Text('$stock / $max', style: const TextStyle(fontSize: 11)),
                            ],
                          ),
                          trailing: Chip(
                            label: Text(critique ? 'Critique' : 'OK'),
                            backgroundColor: critique ? Colors.red.shade100 : Colors.green.shade100,
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  bool _isExpired(String? date) {
    if (date == null || date.isEmpty) return false;
    final dt = DateTime.tryParse(date);
    return dt != null && dt.isBefore(DateTime.now());
  }

  Widget _statTile(String label, String value, {Color? color}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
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

  Future<void> _saisir(Map<String, dynamic> item) async {
    final id = item['id'];
    if (id == null) return;
    final resultatCtrl = TextEditingController();
    final commentCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Résultat — ${item['type_examen'] ?? 'Examen'}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: resultatCtrl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Résultat'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: commentCtrl,
                decoration: const InputDecoration(labelText: 'Commentaire (optionnel)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true || resultatCtrl.text.trim().isEmpty) {
      resultatCtrl.dispose();
      commentCtrl.dispose();
      return;
    }
    try {
      await _api.saisirResultatExamen(
        parseIdOrThrow(id),
        resultat: resultatCtrl.text.trim(),
        commentaire: commentCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Résultat enregistré')));
        _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'enregistrer le résultat')),
        );
      }
    }
    resultatCtrl.dispose();
    commentCtrl.dispose();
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
                    trailing: FilledButton(
                      onPressed: () => _saisir(item),
                      child: const Text('Saisir'),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
