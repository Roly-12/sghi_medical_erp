import 'package:flutter/material.dart';
import '../services/site_settings_service.dart';

/// Logo établissement — équivalent `SiteLogo.vue`.
class SiteLogo extends StatelessWidget {
  const SiteLogo({super.key, this.size = 56, this.variant = 'dark'});

  final double size;

  /// dark = sur fond coloré, light = sur fond blanc
  final String variant;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SiteSettingsService.instance,
      builder: (context, _) => _buildLogo(),
    );
  }

  Widget _buildLogo() {
    final url = SiteSettingsService.instance.logoUrl;
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.2),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    final onDark = variant == 'dark';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.15)
            : SiteSettingsService.instance.primaryColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.2),
        border: onDark
            ? null
            : Border.all(
                color: SiteSettingsService.instance.primaryColor.withValues(
                  alpha: 0.3,
                ),
              ),
      ),
      child: Icon(
        Icons.local_hospital,
        size: size * 0.55,
        color: onDark
            ? Colors.white
            : SiteSettingsService.instance.primaryColor,
      ),
    );
  }
}
