import 'package:flutter/material.dart';
import '../services/site_settings_service.dart';
import '../theme/sghi_theme.dart';

/// Pied de page — mêmes infos contact que `SiteFooter.vue` (web).
class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SiteSettingsService.instance;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: const BoxDecoration(
        color: SghiTheme.sand,
        border: Border(top: BorderSide(color: SghiTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.nomSite, style: const TextStyle(fontWeight: FontWeight.bold, color: SghiTheme.ink)),
          if (s.telephoneContact.isNotEmpty)
            Text('Tél. ${s.telephoneContact}', style: const TextStyle(fontSize: 12, color: SghiTheme.inkMuted)),
          if (s.emailContact.isNotEmpty)
            Text(s.emailContact, style: const TextStyle(fontSize: 12, color: SghiTheme.inkMuted)),
          if (s.footerTexte.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(s.footerTexte, style: const TextStyle(fontSize: 11, color: SghiTheme.inkMuted)),
          ],
        ],
      ),
    );
  }
}
