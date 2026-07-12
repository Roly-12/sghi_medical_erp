import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  final _api = ApiService();
  Map<String, dynamic> _site = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _site = await _api.getParametresSite();
    } catch (e) {
      debugPrint('AboutScreen: échec chargement paramètres site ($e) — valeurs par défaut utilisées.');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final nom = _site['nom_site']?.toString() ?? 'SGHI Medical';
    return Scaffold(
      appBar: AppBar(
        title: const Text('À propos'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nom,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Centre Hospitalier Universitaire — Brazzaville, République du Congo',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _section(
                  'Bienvenue',
                  '$nom est un établissement de santé de référence en République du Congo. '
                  'Consultations, urgences, laboratoire, pharmacie et hospitalisation.',
                ),
                _section(
                  'Notre mission',
                  'Soigner, prévenir et accompagner chaque patient avec des protocoles rigoureux '
                  'et une équipe qualifiée.',
                ),
                _section(
                  'Plateforme numérique',
                  'Dossier patient, rendez-vous en ligne, résultats labo, facturation et '
                  'gestion des stocks pour le personnel soignant.',
                ),
                const SizedBox(height: 8),
                const Text('Nos engagements', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                _bullet('Services de qualité à tarifs transparents'),
                _bullet('Partenariats assurances et tiers-payant'),
                _bullet('Urgences et spécialistes 24h/24'),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.contact),
                  icon: const Icon(Icons.contact_mail),
                  label: const Text('Nous contacter'),
                ),
              ],
            ),
    );
  }

  Widget _section(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(body, style: const TextStyle(height: 1.5, color: Colors.black87)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(left: 8, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle, color: Colors.teal, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
