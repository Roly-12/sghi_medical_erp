import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/app_scaffold.dart';
import '../config/app_routes.dart';

class MedecinHubScreen extends StatefulWidget {
  const MedecinHubScreen({super.key});

  @override
  State<MedecinHubScreen> createState() => _MedecinHubScreenState();
}

class _MedecinHubScreenState extends State<MedecinHubScreen> {
  final _apiService = ApiService();
  
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  String? _username;

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadUser();
  }

  Future<void> _loadUser() async {
    _username = await AuthService.getDisplayName();
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final stats = await _apiService.getDashboardStats();
      setState(() {
        _stats = stats.isNotEmpty ? stats[0] : {};
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Espace Médecin',
      variant: 'staff',
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Dr $_username', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            const Text('Bienvenue dans votre espace médecin', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('Vos statistiques', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      children: [
                        _stat('Consultations', _stats['nb_consultations']?.toString() ?? '0', Icons.medical_services, Colors.blue),
                        _stat('Ordonnances', _stats['nb_prescriptions']?.toString() ?? '0', Icons.description, Colors.green),
                        _stat('Rendez-vous', _stats['nb_rdv']?.toString() ?? '0', Icons.calendar_today, Colors.orange),
                        _stat('Patients', _stats['total_patients']?.toString() ?? '0', Icons.people, Colors.purple),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text('Actions rapides', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    _actionCard('Mon Agenda', Icons.calendar_month, () => Navigator.pushNamed(context, AppRoutes.agenda)),
                    _actionCard('Mes Patients', Icons.people, () => Navigator.pushNamed(context, AppRoutes.patients)),
                    _actionCard('Messagerie', Icons.message, () => Navigator.pushNamed(context, AppRoutes.messages)),
                    _actionCard('Ordonnances', Icons.medication, () => Navigator.pushNamed(context, AppRoutes.pharmacyOrders)),
                    const SizedBox(height: 24),
                    const Text('Dernières activités', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    _activityCard('Consultation terminée', 'Patient: Jean Dupont', 'Il y a 2h'),
                    _activityCard('Ordonnance signée', 'Patient: Marie Martin', 'Il y a 3h'),
                    _activityCard('Nouveau rendez-vous', 'Patient: Pierre Bernard', 'Il y a 5h'),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _stat(String title, String value, IconData icon, Color color) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Text(title, style: TextStyle(color: Colors.grey.shade600)),
            ],
          ),
        ),
      );

  Widget _actionCard(String title, IconData icon, VoidCallback onTap) => Card(
        child: ListTile(
          leading: Icon(icon, color: Colors.indigo),
          title: Text(title),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: onTap,
        ),
      );

  Widget _activityCard(String title, String subtitle, String time) => Card(
        child: ListTile(
          leading: const Icon(Icons.history, color: Colors.grey),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: Text(time, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ),
      );
}
