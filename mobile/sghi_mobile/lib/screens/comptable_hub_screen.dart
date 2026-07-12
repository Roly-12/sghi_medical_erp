import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../utils/format_utils.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';

/// Équivalent `ComptableHub.vue`.
class ComptableHubScreen extends StatefulWidget {
  const ComptableHubScreen({super.key});

  @override
  State<ComptableHubScreen> createState() => _ComptableHubScreenState();
}

class _ComptableHubScreenState extends State<ComptableHubScreen> {
  HubUserContext? _user;
  Map<String, String> _stats = {};
  List<Map<String, dynamic>> _transactions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await HubUserContext.load();
    try {
      final data = await HubStatsLoader.comptable();
      _stats = Map<String, String>.from(data['stats'] as Map? ?? {});
      _transactions = List<Map<String, dynamic>>.from(data['transactions'] as List? ?? []);
    } catch (_) {
      _stats = {};
      _transactions = [];
    }
    if (mounted) {
      setState(() {
        _user = user;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Comptabilité CHU',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Comptabilité CHU',
        subtitle: 'Enregistrement des paiements espèces et suivi des encaissements.',
        userName: _user?.displayName,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Factures en attente', _stats['enAttente'] ?? '0', accent: Colors.amber.shade700),
          HubStatItem('Payées aujourd\'hui', _stats['payeesJour'] ?? '0', accent: Colors.green),
          HubStatItem('Encaissements espèces', FormatUtils.fcfa(_stats['especes']), accent: Colors.blue),
          HubStatItem('Mobile (MTN/Airtel)', FormatUtils.fcfa(_stats['mobile']), accent: Colors.purple),
        ],
        extraSections: [
          HubListSection(
            title: 'Dernières transactions',
            emptyText: 'Aucune transaction récente',
            items: _transactions.take(5).toList(),
            itemBuilder: (_, raw) {
              final t = raw as Map<String, dynamic>;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t['patient']?.toString() ?? '—', style: const TextStyle(fontWeight: FontWeight.w500)),
                subtitle: Text('${t['mode_paiement'] ?? '—'} · ${FormatUtils.shortDate(t['date_paiement']?.toString())}'),
                trailing: Text(
                  FormatUtils.fcfa(t['montant']),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                ),
              );
            },
          ),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.comptabilitePaiements, icon: Icons.payments, title: 'Paiements espèces', desc: 'Enregistrer un règlement patient au guichet.', iconBg: Color(0xFFFFFBEB), iconColor: Color(0xFFB45309)),
          HubQuickLink(route: AppRoutes.comptabiliteJournal, icon: Icons.menu_book, title: 'Journal comptable', desc: 'Écritures et traçabilité.', iconBg: Color(0xFFFFFBEB), iconColor: Color(0xFFB45309)),
          HubQuickLink(route: AppRoutes.billing, icon: Icons.receipt_long, title: 'Factures', desc: 'Consultation des factures en attente.', iconBg: Color(0xFFFFFBEB), iconColor: Color(0xFFB45309)),
        ],
      ),
    );
  }
}
