import 'package:flutter/material.dart';
import '../navigation/app_drawer.dart';
import '../services/site_settings_service.dart';
import 'sghi_app_bar.dart';
import 'theme_toggle.dart';

/// Layout avec drawer (équivalent PatientShell / staff sidebar web).
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.variant = 'patient',
    this.actions,
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  final String title;
  final Widget body;
  final String variant;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: SiteSettingsService.instance.primaryColor,
        foregroundColor: Colors.white,
        title: SghiAppBarTitle(title: title),
        actions: [
          ...?actions,
          const ThemeToggle(iconColor: Colors.white),
        ],
      ),
      drawer: AppDrawer(variant: variant),
      body: body,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}
