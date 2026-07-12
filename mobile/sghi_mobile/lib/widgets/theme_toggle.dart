import 'package:flutter/material.dart';
import '../services/theme_settings_service.dart';

/// Bascule mode clair / sombre — équivalent `ThemeToggle.vue`.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.iconColor});

  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeSettingsService.instance,
      builder: (context, _) {
        final dark = ThemeSettingsService.instance.darkMode;
        return IconButton(
          tooltip: dark ? 'Mode clair' : 'Mode sombre',
          onPressed: () => ThemeSettingsService.instance.setDarkMode(!dark),
          icon: Icon(
            dark ? Icons.light_mode : Icons.dark_mode,
            color: iconColor,
          ),
        );
      },
    );
  }
}
