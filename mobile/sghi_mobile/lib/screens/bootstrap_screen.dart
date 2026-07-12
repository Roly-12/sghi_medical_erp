import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/api_status_service.dart';
import '../services/setup_gate_service.dart';
import '../services/site_settings_service.dart';

/// Point d’entrée — gate installation + sonde API (P0 web).
class BootstrapScreen extends StatefulWidget {
  const BootstrapScreen({super.key});

  @override
  State<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<BootstrapScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final api = ApiService();
    await SiteSettingsService.instance.load(force: true);

    final ok = await api.probeHealth();
    if (!ok) {
      debugPrint('[SGHI] Sonde API échouée au démarrage');
      ApiStatusService.instance.setUnreachable(value: true);
    } else {
      ApiStatusService.instance.setUnreachable(value: false);
    }

    final needsSetup = await SetupGateService.fetchNeedsSetup();
    if (!mounted) return;

    final target = needsSetup ? AppRoutes.installation : AppRoutes.accueil;
    Navigator.pushReplacementNamed(context, target);
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Initialisation SGHI…'),
          ],
        ),
      ),
    );
  }
}
