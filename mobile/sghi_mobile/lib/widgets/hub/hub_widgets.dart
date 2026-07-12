import 'package:flutter/material.dart';
import '../../config/app_routes.dart';
import '../../services/site_settings_service.dart';
import '../../theme/sghi_theme.dart';

class HubStatItem {
  const HubStatItem(this.label, this.value, {this.accent});
  final String label;
  final String value;
  final Color? accent;
}

class HubQuickLink {
  const HubQuickLink({
    required this.route,
    required this.icon,
    required this.title,
    required this.desc,
    this.iconBg,
    this.iconColor,
  });
  final String route;
  final IconData icon;
  final String title;
  final String desc;
  final Color? iconBg;
  final Color? iconColor;
}

/// Bouton profil pour l'AppBar des hubs staff.
class HubProfileAction extends StatelessWidget {
  const HubProfileAction({super.key, this.photoUrl});
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Mon profil',
      onPressed: () => Navigator.pushNamed(context, AppRoutes.profil),
      icon: CircleAvatar(
        radius: 16,
        backgroundImage: photoUrl != null && photoUrl!.isNotEmpty ? NetworkImage(photoUrl!) : null,
        child: photoUrl == null || photoUrl!.isEmpty ? const Icon(Icons.person, size: 18) : null,
      ),
    );
  }
}

/// Corps de page hub aligné sur les *Hub.vue du frontend web.
class RoleHubBody extends StatelessWidget {
  const RoleHubBody({
    super.key,
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.quickLinks,
    this.userName,
    this.photoUrl,
    this.roleBadge,
    this.extraSections = const [],
    this.onRefresh,
    this.loading = false,
    this.scrollable = true,
  });

  final String title;
  final String subtitle;
  final String? userName;
  final String? photoUrl;
  final String? roleBadge;
  final List<HubStatItem> stats;
  final List<HubQuickLink> quickLinks;
  final List<Widget> extraSections;
  final Future<void> Function()? onRefresh;
  final bool loading;
  /// `false` quand le corps est placé dans un autre scrollable (évite ListView imbriqué).
  final bool scrollable;

  List<Widget> _children(BuildContext context) {
    final primary = SiteSettingsService.instance.primaryColor;
    return [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.35)),
                  if (userName != null) ...[
                    const SizedBox(height: 8),
                    Text(userName!, style: TextStyle(fontWeight: FontWeight.w600, color: primary)),
                  ],
                  if (roleBadge != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: SghiTheme.tealSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(roleBadge!, style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ],
              ),
            ),
            if (photoUrl != null && photoUrl!.isNotEmpty)
              CircleAvatar(radius: 28, backgroundImage: NetworkImage(photoUrl!))
            else if (userName != null)
              CircleAvatar(
                radius: 28,
                backgroundColor: SghiTheme.tealSoft,
                child: Icon(Icons.person, color: primary, size: 32),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (loading)
          const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
        else ...[
          if (stats.isNotEmpty) ...[
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.25,
              children: stats.map((s) => _StatCard(item: s)).toList(),
            ),
            const SizedBox(height: 20),
          ],
          ...extraSections,
          if (quickLinks.isNotEmpty) ...[
            const Text('Accès rapide', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.25,
              children: quickLinks.map((l) => _QuickLinkCard(link: l)).toList(),
            ),
          ],
        ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final children = _children(context);
    if (!scrollable) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
    }
    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: children,
    );
    if (onRefresh == null) return body;
    return RefreshIndicator(onRefresh: onRefresh!, child: body);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.item});
  final HubStatItem item;

  @override
  Widget build(BuildContext context) {
    final accent = item.accent ?? SiteSettingsService.instance.primaryColor;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              item.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                item.value,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLinkCard extends StatelessWidget {
  const _QuickLinkCard({required this.link});
  final HubQuickLink link;

  @override
  Widget build(BuildContext context) {
    final bg = link.iconBg ?? SghiTheme.tealSoft;
    final fg = link.iconColor ?? SiteSettingsService.instance.primaryColor;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.pushNamed(context, link.route),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                child: Icon(link.icon, color: fg, size: 24),
              ),
              const SizedBox(height: 10),
              Text(link.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 4),
              Text(link.desc, style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.3), maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section liste (transactions, RDV prioritaires…).
class HubListSection extends StatelessWidget {
  const HubListSection({
    super.key,
    required this.title,
    required this.emptyText,
    required this.items,
    required this.itemBuilder,
    this.trailingAction,
  });

  final String title;
  final String emptyText;
  final List<dynamic> items;
  final Widget Function(BuildContext, dynamic) itemBuilder;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ?trailingAction,
          ],
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(emptyText, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          )
        else
          ...items.map((e) => itemBuilder(context, e)),
        const SizedBox(height: 20),
      ],
    );
  }
}
