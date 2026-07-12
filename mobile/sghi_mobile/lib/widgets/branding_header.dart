import 'package:flutter/material.dart';
import '../services/site_settings_service.dart';
import 'site_logo.dart';

/// En-tête branding (logo + nom + sous-titre) — comme sidebar web.
class BrandingHeader extends StatelessWidget {
  const BrandingHeader({
    super.key,
    this.variant = 'dark',
    this.subtitle,
    this.compact = false,
  });

  final String variant;
  final String? subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final site = SiteSettingsService.instance;
    final logoSize = compact ? 40.0 : 56.0;
    final textColor = variant == 'dark' ? Colors.white : Colors.black87;
    final mutedColor = variant == 'dark'
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.grey.shade600;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 220 || compact;
        final title = Text(
          site.nomSite,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textColor,
            fontSize: compact ? 15 : 18,
            fontWeight: FontWeight.bold,
          ),
        );
        final sub = Text(
          subtitle ?? 'CHU · Brazzaville · République du Congo',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: mutedColor, fontSize: compact ? 10 : 12),
        );

        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SiteLogo(size: logoSize, variant: variant),
              const SizedBox(height: 8),
              title,
              const SizedBox(height: 4),
              sub,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SiteLogo(size: logoSize, variant: variant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title,
                  const SizedBox(height: 4),
                  sub,
                  if (site.telephoneContact.isNotEmpty && !compact) ...[
                    const SizedBox(height: 4),
                    Text(
                      site.telephoneContact,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: variant == 'dark' ? Colors.white70 : Colors.grey.shade700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
