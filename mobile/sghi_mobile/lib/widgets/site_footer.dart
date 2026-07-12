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
      decoration: BoxDecoration(
        color: SghiTheme.sandOf(context),
        border: Border(top: BorderSide(color: SghiTheme.borderOf(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.nomSite, style: TextStyle(fontWeight: FontWeight.bold, color: SghiTheme.inkOf(context))),
          if (s.telephoneContact.isNotEmpty)
            Text('Tél. ${s.telephoneContact}', style: TextStyle(fontSize: 12, color: SghiTheme.inkMutedOf(context))),
          if (s.emailContact.isNotEmpty)
            Text(s.emailContact, style: TextStyle(fontSize: 12, color: SghiTheme.inkMutedOf(context))),
          if (s.footerTexte.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(s.footerTexte, style: TextStyle(fontSize: 11, color: SghiTheme.inkMutedOf(context))),
          ],
        ],
      ),
    );
  }
}
