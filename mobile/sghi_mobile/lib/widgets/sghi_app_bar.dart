import 'package:flutter/material.dart';
import '../navigation/app_drawer.dart';
import '../services/site_settings_service.dart';
import 'site_logo.dart';
import 'theme_toggle.dart';

/// Titre AppBar avec logo établissement (visible sur tous les écrans staff).
class SghiAppBarTitle extends StatelessWidget {
  const SghiAppBarTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SiteLogo(size: 28, variant: 'dark'),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// AppBar SGHI — couleur site + logo + actions communes.
class SghiAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SghiAppBar({
    super.key,
    required this.title,
    this.actions,
    this.showThemeToggle = true,
  });

  final String title;
  final List<Widget>? actions;
  final bool showThemeToggle;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: SiteSettingsService.instance.primaryColor,
      foregroundColor: Colors.white,
      title: SghiAppBarTitle(title: title),
      actions: [
        ...?actions,
        if (showThemeToggle) const ThemeToggle(iconColor: Colors.white),
      ],
    );
  }
}

/// Scaffold staff avec drawer + AppBar brandée.
class SghiStaffScaffold extends StatelessWidget {
  const SghiStaffScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SghiAppBar(title: title, actions: actions),
      drawer: const AppDrawer(variant: 'staff'),
      body: body,
      floatingActionButton: floatingActionButton,
    );
  }
}
