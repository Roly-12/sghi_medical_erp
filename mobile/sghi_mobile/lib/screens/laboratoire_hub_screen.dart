import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../widgets/app_scaffold.dart';

class LaboratoireHubScreen extends StatelessWidget {
  const LaboratoireHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Laboratoire — Biologiste',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(context, 'Validation', 'Valider les résultats', Icons.verified, AppRoutes.biologisteValidation),
          _card(context, 'Résultats', 'Historique des analyses', Icons.science, AppRoutes.biologisteResultats),
          _card(context, 'Prescriptions', 'Examens prescrits', Icons.biotech, AppRoutes.laboratory),
          _card(context, 'Notifications', 'Alertes labo', Icons.notifications, AppRoutes.notifications),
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
