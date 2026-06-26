import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../widgets/app_scaffold.dart';

class LaborantinHubScreen extends StatelessWidget {
  const LaborantinHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Laboratoire — Laborantin',
      variant: 'staff',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(context, 'Tableau de bord', 'Vue d\'ensemble', Icons.dashboard, AppRoutes.laborantinDashboard),
          _card(context, 'Échantillons', 'File d\'attente', Icons.inventory_2, AppRoutes.laborantinSamples),
          _card(context, 'Saisie résultats', 'Entrer les résultats', Icons.science, AppRoutes.laborantinResults),
          _card(context, 'Inventaire', 'Réactifs', Icons.biotech, AppRoutes.laborantinInventory),
          _card(context, 'Notifications', 'Alertes', Icons.notifications, AppRoutes.notifications),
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
