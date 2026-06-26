import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../config/app_routes.dart';
import '../utils/staff_menu.dart';
import '../widgets/app_scaffold.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _apiService = ApiService();
  final _storageService = StorageService();

  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  bool _isOffline = false;
  String? _username;
  String? _role;
  List<StaffMenuItem> _menu = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadUser();
  }

  Future<void> _loadUser() async {
    _username = await AuthService.getDisplayName();
    _role = await AuthService.getRole();
    _menu = staffMenuForRole(_role);
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final stats = await _apiService.getDashboardStats();
      setState(() {
        _stats = stats.isNotEmpty ? stats[0] : {};
        _isOffline = false;
      });
    } catch (e) {
      final localStats = await _storageService.getLocalStats();
      setState(() {
        _stats = localStats;
        _isOffline = true;
      });
    }
    setState(() => _isLoading = false);
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.accueil);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: staffRoleLabel(_role),
      variant: 'staff',
      actions: [
        if (_isOffline) const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.offline_bolt, color: Colors.orange)),
        IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout),
      ],
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Bonjour $_username', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          Text(staffRoleLabel(_role), style: TextStyle(color: Colors.grey.shade600)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      children: [
                        _stat('Patients', _stats['total_patients']?.toString() ?? '0', Icons.people, Colors.blue),
                        _stat('Lits occupés', _stats['lits_occupes']?.toString() ?? '0', Icons.bed, Colors.orange),
                        _stat('Hospitalisations', _stats['hospitalisations_actives']?.toString() ?? '0', Icons.local_hospital, Colors.green),
                        _stat('Occupation', '${_stats['taux_occupation'] ?? 0}%', Icons.percent, Colors.purple),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Accès rapide', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _menu
                          .map((m) => _action(m.label, m.icon, m.route))
                          .toList(),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _action('À propos', Icons.info_outline, AppRoutes.aPropos),
                        _action('Contact', Icons.contact_mail, AppRoutes.contact),
                      ],
                    ),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Patients'),
          NavigationDestination(icon: Icon(Icons.science), label: 'Labo'),
          NavigationDestination(icon: Icon(Icons.bed), label: 'Lits'),
        ],
        onDestinationSelected: (i) {
          final routes = ['/home', AppRoutes.patients, AppRoutes.agenda, AppRoutes.beds];
          if (i > 0 && i < routes.length) {
            Navigator.pushNamed(context, routes[i]);
          }
        },
      ),
    );
  }

  Widget _stat(String t, String v, IconData icon, Color c) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: c),
            const SizedBox(height: 8),
            Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(t, style: TextStyle(color: Colors.grey.shade600)),
          ]),
        ),
      );

  Widget _action(String t, IconData icon, String route) => ActionChip(
        avatar: Icon(icon, size: 18, color: Colors.indigo),
        label: Text(t),
        onPressed: () => Navigator.pushNamed(context, route),
      );
}
