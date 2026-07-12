import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../services/sse_service.dart';
import '../services/site_settings_service.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/site_footer.dart';
import '../widgets/site_logo.dart';
import '../theme/sghi_theme.dart';

class _QuickLink {
  const _QuickLink(this.route, this.icon, this.label, this.desc);
  final String route;
  final IconData icon;
  final String label;
  final String desc;
}

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  final _api = ApiService();
  final _sse = SseService();
  String _name = '';
  String? _photoUrl;
  List<Map<String, dynamic>> _rdvs = [];
  List<Map<String, dynamic>> _doctors = [];
  int _pendingInvoices = 0;
  Map<String, dynamic> _mesStats = {};
  String _derniereActivite = '';
  bool _loading = true;
  String? _error;

  static const _quickLinks = [
    _QuickLink(AppRoutes.medecins, Icons.medical_services, 'Annuaire', 'Médecins'),
    _QuickLink(AppRoutes.rendezVous, Icons.calendar_month, 'Rendez-vous', 'Réserver'),
    _QuickLink(AppRoutes.pharmacieBoutique, Icons.medication, 'Pharmacie', 'Commander'),
    _QuickLink(AppRoutes.messages, Icons.chat, 'Messagerie', 'Contacter'),
    _QuickLink(AppRoutes.billing, Icons.receipt_long, 'Factures', 'Payer'),
    _QuickLink(AppRoutes.mesResultats, Icons.science, 'Résultats', 'Labo'),
    _QuickLink(AppRoutes.monPlanSoins, Icons.healing, 'Plan de soins', 'Suivi'),
    _QuickLink(AppRoutes.rappelsMedicaments, Icons.alarm, 'Rappels', 'Médicaments'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
    if (!kIsWeb) {
      _sse.connect();
      _sse.events.listen((event) {
        if (!mounted) return;
        if (event.type == 'rdv') {
          _api.getMesRendezVous().then((r) {
            if (mounted) setState(() => _rdvs = r);
          }).catchError((_) {});
        }
      });
    }
  }

  @override
  void dispose() {
    _sse.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    await SiteSettingsService.instance.load();
    _name = await AuthService.getDisplayName() ?? 'Patient';
    try {
      final results = await Future.wait([
        _api.getMesRendezVous(),
        _api.getFacturesStats(),
        _api.getMesStatistiques(),
        _api.getPublicDoctors(),
        _api.getMe(),
      ]);
      _rdvs = results[0] as List<Map<String, dynamic>>;
      final factStats = results[1] as Map<String, dynamic>;
      _mesStats = results[2] as Map<String, dynamic>;
      _doctors = results[3] as List<Map<String, dynamic>>;
      final me = results[4] as Map<String, dynamic>;
      _pendingInvoices = (factStats['en_attente'] as num?)?.toInt() ?? 0;
      final da = _mesStats['derniere_activite']?.toString();
      _derniereActivite = da != null && da.isNotEmpty
          ? DateTime.tryParse(da)?.toLocal().toString().split(' ').first ?? ''
          : '';
      final photo = me['photo']?.toString();
      _photoUrl = SiteSettingsService.resolveLogoUrl(photo);
      if (_photoUrl != null && _photoUrl!.isEmpty) _photoUrl = null;
    } catch (_) {
      _error = 'Certaines informations n\'ont pas pu être chargées. Tirez vers le bas pour réessayer.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.accueil);
  }

  String _formatRdvDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SiteLogo(size: 56, variant: 'light'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Espace patient',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: SiteSettingsService.instance.primaryColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              'Bonjour, $_name',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'CHU · Brazzaville',
                              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, AppRoutes.profil),
                        child: CircleAvatar(
                          radius: 26,
                          backgroundColor: SghiTheme.tealSoft,
                          backgroundImage: _photoUrl != null ? NetworkImage(_photoUrl!) : null,
                          child: _photoUrl == null
                              ? Icon(Icons.person, color: SiteSettingsService.instance.primaryColor)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.orange.shade800, size: 20),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(child: _statCard('Prochains RDV', '${_rdvs.length}')),
                      const SizedBox(width: 12),
                      Expanded(child: _statCard('Factures en attente', '$_pendingInvoices')),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _sectionHeader('Prochains rendez-vous', AppRoutes.rendezVous),
                  const SizedBox(height: 8),
                  if (_rdvs.isEmpty)
                    _emptyBox(Icons.calendar_month, 'Aucun rendez-vous planifié')
                  else
                    ..._rdvs.take(3).map((r) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.event, color: SiteSettingsService.instance.primaryColor),
                            title: Text(r['medecin']?.toString() ?? ''),
                            subtitle: Text(_formatRdvDate(r['date_heure']?.toString())),
                            trailing: Chip(
                              label: Text(r['statut']?.toString() ?? '', style: const TextStyle(fontSize: 10)),
                            ),
                          ),
                        )),
                  const SizedBox(height: 20),
                  _sectionHeader('Mes statistiques', null),
                  if (_derniereActivite.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Dernière activité : $_derniereActivite',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(child: _statCard('Consultations', '${_mesStats['nb_consultations'] ?? 0}')),
                      const SizedBox(width: 8),
                      Expanded(child: _statCard('RDV', '${_mesStats['nb_rdv'] ?? 0}')),
                      const SizedBox(width: 8),
                      Expanded(child: _statCard('Examens', '${_mesStats['nb_examens'] ?? 0}')),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('Mes services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.15,
                    children: _quickLinks
                        .map((q) => InkWell(
                              onTap: () => Navigator.pushNamed(context, q.route),
                              borderRadius: BorderRadius.circular(12),
                              child: Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(q.icon, color: SiteSettingsService.instance.primaryColor, size: 28),
                                      const SizedBox(height: 8),
                                      Text(q.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      Text(q.desc, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                    ],
                                  ),
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 24),
                  _sectionHeader('Médecins disponibles', AppRoutes.medecins),
                  const SizedBox(height: 8),
                  if (_doctors.isEmpty)
                    _emptyBox(Icons.medical_services, 'Annuaire en cours de chargement…')
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.85,
                      ),
                      itemCount: _doctors.length > 4 ? 4 : _doctors.length,
                      itemBuilder: (_, i) {
                        final m = _doctors[i];
                        return Card(
                          child: InkWell(
                            onTap: () => Navigator.pushNamed(context, AppRoutes.rendezVous),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: SghiTheme.tealSoft,
                                    backgroundImage: m['photo'] != null && m['photo'].toString().isNotEmpty
                                        ? NetworkImage(m['photo'].toString())
                                        : null,
                                    child: m['photo'] == null || m['photo'].toString().isEmpty
                                        ? Icon(Icons.person, color: SiteSettingsService.instance.primaryColor)
                                        : null,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Dr ${m['nom'] ?? ''}',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    m['specialite']?.toString() ?? '',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 28),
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
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
        onDestinationSelected: (i) {
          switch (i) {
            case 1:
              Navigator.pushNamed(context, AppRoutes.rendezVous);
            case 2:
              Navigator.pushNamed(context, AppRoutes.billing);
            case 3:
              Navigator.pushNamed(context, AppRoutes.profil);
          }
        },
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, String? route) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (route != null)
          TextButton(onPressed: () => Navigator.pushNamed(context, route), child: const Text('Voir tout')),
      ],
    );
  }

  Widget _emptyBox(IconData icon, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text(text, style: TextStyle(color: Colors.grey.shade600, fontSize: 13), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
