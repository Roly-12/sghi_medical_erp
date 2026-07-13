import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/setup_gate_service.dart';

/// Redirige vers `/installation` si la base PostgreSQL est vide (comme le router Vue).
mixin SetupGateRedirect<T extends StatefulWidget> on State<T> {
  bool _setupGateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _enforceSetupGate());
  }

  Future<void> _enforceSetupGate() async {
    if (_setupGateChecked || !mounted) return;
    _setupGateChecked = true;
    try {
      final needs = await SetupGateService.fetchNeedsSetup();
      if (!mounted || !needs) return;
      Navigator.pushReplacementNamed(context, AppRoutes.installation);
    } catch (_) {
      /* Bootstrap ou écran dédié gère l'échec réseau */
    }
  }
}
