import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/site_settings_service.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/branding_header.dart';

/// Équivalent `HomeLanding.vue`.
class HomeLandingScreen extends StatefulWidget {
  const HomeLandingScreen({super.key});

  @override
  State<HomeLandingScreen> createState() => _HomeLandingScreenState();
}

class _HomeLandingScreenState extends State<HomeLandingScreen> {
  final _api = ApiService();
  String _siteName = 'SGHI Medical';
  List<Map<String, dynamic>> _doctors = [];
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _loadError = null;
    try {
      final s = await _api.getParametresSite();
      _siteName = s['nom_site']?.toString() ?? _siteName;
      _doctors = await _api.getDoctorsAnnuaire();
    } catch (e) {
      _doctors = [];
      _loadError = e.toString();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: _siteName,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    SiteSettingsService.instance.primaryColor,
                    SiteSettingsService.instance.primaryColor.withValues(alpha: 0.8),
                  ],
                ),
              ),
              child: BrandingHeader(
                variant: 'dark',
                subtitle: SiteSettingsService.instance.adresseSiege,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _cta(context, 'Rendez-vous', Icons.calendar_month, AppRoutes.rendezVous),
                _cta(context, 'Médecins', Icons.medical_services, AppRoutes.medecins),
                _cta(context, 'Pharmacie', Icons.medication, AppRoutes.pharmacieBoutique),
                _cta(context, 'Connexion', Icons.login, AppRoutes.login),
              ],
            ),
            const SizedBox(height: 24),
            const Text('Nos médecins', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (_loadError != null)
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Médecins non chargés.\nAPI : ${ApiConfig.baseUrl}\nRelancez avec --dart-define=API_BASE_URL=http://IP_PC:8000/api/v1',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              )
            else if (_doctors.isEmpty)
              const Text('Aucun médecin — vérifiez /manage/ médecins', style: TextStyle(color: Colors.grey))
            else
              ..._doctors.take(5).map((m) => Card(
                    child: ListTile(
                      title: Text('Dr ${m['nom']} ${m['prenom'] ?? ''}'),
                      subtitle: Text(m['specialite']?.toString() ?? ''),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, AppRoutes.rendezVous),
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _cta(BuildContext ctx, String label, IconData icon, String route) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: Colors.indigo),
      label: Text(label),
      onPressed: () => Navigator.pushNamed(ctx, route),
    );
  }
}
