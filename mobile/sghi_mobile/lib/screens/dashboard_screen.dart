import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/hub_user_context.dart';
import '../utils/staff_menu.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `Dashboard.vue` (admin / personnel général).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = ApiService();
  HubUserContext? _user;
  Map<String, dynamic> _dash = {};
  List<Map<String, dynamic>> _recentPatients = [];
  List<Map<String, dynamic>> _alerts = [];
  Map<String, Map<String, dynamic>> _statsParRole = {};
  bool _loading = true;
  bool _loadingRoleStats = false;
  bool _isOffline = false;
  String? _role;
  List<StaffMenuItem> _menu = [];
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await HubUserContext.load();
    _role = await AuthService.getRole();
    _isAdmin = _role == 'ADMIN' || _role == 'SUPER_ADMIN';
    _menu = staffMenuForRole(_role);
    try {
      final results = await Future.wait([
        _api.getDashboardStats(),
        _api.getPatients(pageSize: 5),
      ]);
      final statsList = List<Map<String, dynamic>>.from(results[0]);
      _dash = statsList.isNotEmpty ? statsList.first : {};
      _recentPatients = List<Map<String, dynamic>>.from(results[1]);
      _recentPatients = _recentPatients.reversed.take(5).toList();
      _isOffline = false;
      _buildAlerts();
      if (_isAdmin) await _loadRoleStats();
    } catch (_) {
      _isOffline = true;
      _dash = {};
      _recentPatients = [];
      _alerts = [];
    }
    if (mounted) {
      setState(() {
        _user = user;
        _loading = false;
      });
    }
  }

  void _buildAlerts() {
    _alerts = [];
    final taux = (_dash['taux_occupation'] as num?)?.toInt() ?? 0;
    final critiques = (_dash['produits_critiques'] as num?)?.toInt() ?? 0;
    if (taux > 90) {
      _alerts.add({
        'title': 'Taux d\'occupation critique',
        'message': '$taux% des lits sont occupés.',
        'type': 'error',
      });
    }
    if (critiques > 0) {
      _alerts.add({
        'title': 'Stock pharmacie critique',
        'message': '$critiques produit(s) sous le seuil.',
        'type': 'warning',
      });
    }
  }

  Future<void> _loadRoleStats() async {
    setState(() => _loadingRoleStats = true);
    const roles = ['MEDECIN', 'PHARMACIEN', 'SECRETAIRE', 'INFIRMIER', 'LABORANTIN'];
    final map = <String, Map<String, dynamic>>{};
    for (final role in roles) {
      map[role] = await _api.getStatistiquesRole(role);
    }
    if (mounted) {
      setState(() {
        _statsParRole = map;
        _loadingRoleStats = false;
      });
    }
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.accueil);
  }

  int get _occupancy => (_dash['taux_occupation'] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: staffRoleLabel(_role),
      variant: 'staff',
      actions: [
        if (_isOffline) const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.offline_bolt, color: Colors.orange)),
        HubProfileAction(photoUrl: _user?.photoUrl),
        IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RoleHubBody(
              onRefresh: _load,
              title: 'Tableau de bord CHU',
              subtitle: 'Vue d\'ensemble hospitalière — SGHI Medical ERP.',
              userName: _user?.displayName,
              photoUrl: _user?.photoUrl,
              roleBadge: _user?.roleBadge,
              stats: [
                HubStatItem('Patients totaux', '${_dash['total_patients'] ?? 0}'),
                HubStatItem('Lits occupés', '${_dash['lits_occupes'] ?? 0}/${_dash['total_lits'] ?? 0}', accent: Colors.indigo),
                HubStatItem('Hospitalisations actives', '${_dash['hospitalisations_actives'] ?? 0}', accent: Colors.green),
                HubStatItem('Produits critiques', '${_dash['produits_critiques'] ?? 0}', accent: Colors.red),
              ],
              extraSections: [
                if (_isOffline)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(Icons.wifi_off, color: Colors.orange.shade700),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Mode hors ligne', style: TextStyle(color: Colors.orange.shade700))),
                    ]),
                  ),
                if (_dash['total_lits'] != null && (_dash['total_lits'] as num) > 0) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: _occupancy / 100, minHeight: 8, color: Colors.indigo),
                  ),
                  const SizedBox(height: 20),
                ],
                if (_isAdmin) _roleStatsSection(),
                _recentPatientsSection(),
                _alertsSection(),
              ],
              quickLinks: _menu
                  .take(8)
                  .map((m) => HubQuickLink(route: m.route, icon: m.icon, title: m.label, desc: 'Accès module'))
                  .toList(),
            ),
    );
  }

  Widget _roleStatsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text('Statistiques par rôle', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Spacer(),
            TextButton(onPressed: _loadingRoleStats ? null : _loadRoleStats, child: const Text('Actualiser')),
          ],
        ),
        const SizedBox(height: 8),
        if (_loadingRoleStats)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Rôle')),
                  DataColumn(label: Text('Utilisateurs')),
                  DataColumn(label: Text('Consultations')),
                  DataColumn(label: Text('RDV')),
                  DataColumn(label: Text('Prescriptions')),
                ],
                rows: _statsParRole.entries.map((e) {
                  final d = e.value;
                  return DataRow(cells: [
                    DataCell(Text(e.key)),
                    DataCell(Text('${d['total_utilisateurs'] ?? 0}')),
                    DataCell(Text('${d['nb_consultations_total'] ?? 0}')),
                    DataCell(Text('${d['nb_rdv_total'] ?? 0}')),
                    DataCell(Text('${d['nb_prescriptions_total'] ?? 0}')),
                  ]);
                }).toList(),
              ),
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _recentPatientsSection() {
    return HubListSection(
      title: 'Derniers patients',
      emptyText: 'Aucun patient récent',
      items: _recentPatients,
      trailingAction: TextButton(onPressed: () => Navigator.pushNamed(context, AppRoutes.patients), child: const Text('Voir tout')),
      itemBuilder: (_, raw) {
        final p = raw as Map<String, dynamic>;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${p['nom'] ?? ''} ${p['prenom'] ?? ''}'.trim()),
            subtitle: Text(p['telephone']?.toString() ?? p['email']?.toString() ?? '—'),
          ),
        );
      },
    );
  }

  Widget _alertsSection() {
    return HubListSection(
      title: 'Alertes système',
      emptyText: 'Aucune alerte pour le moment',
      items: _alerts,
      itemBuilder: (_, raw) {
        final a = raw as Map<String, dynamic>;
        final isError = a['type'] == 'error';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isError ? Colors.red.shade50 : Colors.orange.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isError ? Colors.red.shade200 : Colors.orange.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a['title']?.toString() ?? '', style: TextStyle(fontWeight: FontWeight.w600, color: isError ? Colors.red.shade700 : Colors.orange.shade800)),
              Text(a['message']?.toString() ?? '', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            ],
          ),
        );
      },
    );
  }
}
