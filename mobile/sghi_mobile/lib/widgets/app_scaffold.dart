import 'package:flutter/material.dart';
import '../navigation/app_drawer.dart';
import '../services/site_settings_service.dart';

/// Layout avec drawer (équivalent PatientShell / staff sidebar web).
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.variant = 'patient',
    this.actions,
    this.bottomNavigationBar,
  });

  final String title;
  final Widget body;
  final String variant;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: SiteSettingsService.instance.primaryColor,
        foregroundColor: Colors.white,
        actions: actions,
      ),
      drawer: AppDrawer(variant: variant),
      body: body,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
