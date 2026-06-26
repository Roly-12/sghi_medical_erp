import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../widgets/app_scaffold.dart';

class ComptableHubScreen extends StatelessWidget {
  const ComptableHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Comptabilité CHU',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(context, 'Paiements espèces', 'Enregistrer un règlement guichet', Icons.payments, AppRoutes.comptabilitePaiements),
          _card(context, 'Journal comptable', 'Écritures', Icons.menu_book, AppRoutes.comptabiliteJournal),
          _card(context, 'Factures', 'Consultation', Icons.receipt_long, AppRoutes.billing),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, String title, String subtitle, IconData icon, String route) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.pushNamed(context, route),
      ),
    );
  }
}
