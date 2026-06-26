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
    final logoSize = compact ? 48.0 : 72.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SiteLogo(size: logoSize, variant: variant),
        SizedBox(width: compact ? 12 : 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                site.nomSite,
                style: TextStyle(
                  color: variant == 'dark' ? Colors.white : Colors.black87,
                  fontSize: compact ? 16 : 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle ?? 'CHU · Brazzaville · République du Congo',
                style: TextStyle(
                  color: variant == 'dark' ? Colors.white.withValues(alpha: 0.85) : Colors.grey.shade600,
                  fontSize: compact ? 11 : 12,
                ),
              ),
              if (site.telephoneContact.isNotEmpty && !compact) ...[
                const SizedBox(height: 4),
                Text(
                  site.telephoneContact,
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
  }
}
