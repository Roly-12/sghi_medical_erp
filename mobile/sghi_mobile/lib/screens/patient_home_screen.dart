import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/site_footer.dart';
import '../services/site_settings_service.dart';
import '../theme/sghi_theme.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  final _api = ApiService();
  String _name = '';
  List<Map<String, dynamic>> _rdvs = [];
  List<Map<String, dynamic>> _factures = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _name = await AuthService.getDisplayName() ?? 'Patient';
    try {
      _rdvs = await _api.getMesRendezVous();
      _factures = await _api.getFactures();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.accueil);
  }

  int get _pendingInvoices =>
      _factures.where((f) => f['statut'] != 'PAYEE' && ((f['montant_restant'] as num?) ?? 0) > 0).length;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Mon espace SGHI',
      actions: [
        IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          colors: [
                            SiteSettingsService.instance.primaryColor,
                            SghiTheme.tealLight,
                          ],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bonjour, $_name', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(
                            _pendingInvoices > 0
                                ? '$_pendingInvoices facture(s) en attente'
                                : 'Aucune facture en attente',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Mes services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ...[
                    _tile(Icons.calendar_month, 'Rendez-vous', AppRoutes.rendezVous, Colors.blue),
                    _tile(Icons.science, 'Résultats labo', AppRoutes.mesResultats, Colors.green),
                    _tile(Icons.medication, 'Pharmacie', AppRoutes.pharmacieBoutique, Colors.purple),
                    _tile(Icons.shopping_bag, 'Mes commandes', '/pharmacy-orders', Colors.deepPurple),
                    _tile(Icons.receipt_long, 'Mes factures', AppRoutes.billing, Colors.amber.shade800),
                    _tile(Icons.chat, 'Messages', AppRoutes.messages, Colors.teal),
                    _tile(Icons.healing, 'Plan de soins', AppRoutes.monPlanSoins, SghiTheme.teal),
                    _tile(Icons.alarm, 'Rappels médic.', AppRoutes.rappelsMedicaments, SghiTheme.copper),
                    _tile(Icons.monitor_heart, 'Suivi post-op', AppRoutes.suiviPostOp, Colors.red.shade400),
                  ],
                  const SizedBox(height: 24),
                  const Text('Prochains rendez-vous', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_rdvs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Aucun rendez-vous — réservez un créneau', style: TextStyle(color: Colors.grey)),
                    )
                  else
                    ..._rdvs.take(3).map((r) => Card(
                          child: ListTile(
                            leading: const Icon(Icons.event, color: Colors.indigo),
                            title: Text(r['medecin']?.toString() ?? ''),
                            subtitle: Text(r['date_heure']?.toString() ?? ''),
                            trailing: Chip(label: Text(r['statut']?.toString() ?? '', style: const TextStyle(fontSize: 11))),
                          ),
                        )),
                  const SizedBox(height: 28),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.pushNamed(context, AppRoutes.aPropos),
                        icon: const Icon(Icons.info_outline, size: 20),
                        label: const Text('À propos'),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => Navigator.pushNamed(context, AppRoutes.contact),
                        icon: const Icon(Icons.contact_mail, size: 20),
                        label: const Text('Contact'),
                      ),
                    ],
                  ),
                  const SiteFooter(),
                ],
              ),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'RDV'),
          NavigationDestination(icon: Icon(Icons.receipt), label: 'Factures'),
          NavigationDestination(icon: Icon(Icons.chat), label: 'Messages'),
        ],
        onDestinationSelected: (i) {
          switch (i) {
            case 1:
              Navigator.pushNamed(context, AppRoutes.rendezVous);
            case 2:
              Navigator.pushNamed(context, AppRoutes.billing);
            case 3:
              Navigator.pushNamed(context, AppRoutes.messages);
          }
        },
      ),
    );
  }

  Widget _tile(IconData icon, String label, String route, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, route),
        borderRadius: BorderRadius.circular(12),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 28, color: color),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
