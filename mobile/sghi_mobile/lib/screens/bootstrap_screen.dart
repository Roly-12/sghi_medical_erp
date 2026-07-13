import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/api_status_service.dart';
import '../services/setup_gate_service.dart';
import '../services/site_settings_service.dart';

/// Point d'entrée — gate installation + sonde API (P0).
class BootstrapScreen extends StatefulWidget {
  const BootstrapScreen({super.key});

  @override
  State<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<BootstrapScreen> {
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final api = ApiService();
    SetupGateService.resetCache();
    await SiteSettingsService.instance.load(force: true);

    final ok = await api.probeHealth();
    ApiStatusService.instance.setUnreachable(value: !ok);

    try {
      final needsSetup = await SetupGateService.fetchNeedsSetup(force: true);
      if (!mounted) return;
      final target = needsSetup ? AppRoutes.installation : AppRoutes.accueil;
      Navigator.pushReplacementNamed(context, target);
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Serveur en cours de démarrage. Réessayez dans quelques secondes.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                const Text('Initialisation SGHI…'),
              ] else ...[
                const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                const SizedBox(height: 16),
                Text(
                  _error ?? 'Connexion au serveur impossible.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _boot,
                  child: const Text('Réessayer'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
