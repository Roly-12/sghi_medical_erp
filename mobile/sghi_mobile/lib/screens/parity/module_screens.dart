import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../widgets/app_scaffold.dart';
import '../staff/staff_screens.dart';

class PharmacyInventoryScreen extends StatelessWidget {
  const PharmacyInventoryScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Inventaire pharmacie',
        variant: 'staff',
        loader: () => ApiService().getPharmacyProducts(),
        titleBuilder: (i) => i['nom']?.toString() ?? 'Produit',
        subtitleBuilder: (i) => 'Stock: ${i['quantite_stock']} — ${i['prix_unitaire']} FCFA',
      );
}

class PharmacyMovementScreen extends StatelessWidget {
  const PharmacyMovementScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Mouvements stock',
        variant: 'staff',
        loader: () => ApiService().getPharmacyMovements(),
        titleBuilder: (i) => '${i['type_mouvement']} — ${i['produit'] ?? i['produit_nom']}',
        subtitleBuilder: (i) => 'Qté ${i['quantite']} — ${i['motif'] ?? ''}',
      );
}

class PharmacySuppliersScreen extends StatelessWidget {
  const PharmacySuppliersScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Fournisseurs',
        variant: 'staff',
        loader: () => ApiService().getPharmacySuppliers(),
        titleBuilder: (i) => i['nom']?.toString() ?? '',
        subtitleBuilder: (i) => i['contact_personne']?.toString() ?? i['telephone']?.toString() ?? '',
      );
}

class PharmacyHistoryScreen extends StatelessWidget {
  const PharmacyHistoryScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Historique pharmacie',
        variant: 'staff',
        loader: () => ApiService().getPharmacyMovements(),
        titleBuilder: (i) => i['created_at']?.toString() ?? i['date']?.toString() ?? 'Mouvement',
        subtitleBuilder: (i) => '${i['type_mouvement']} — ${i['produit'] ?? ''}',
      );
}

class InfrastructureScreen extends StatelessWidget {
  const InfrastructureScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Infrastructure',
        variant: 'staff',
        loader: () => ApiService().getBatiments(),
        titleBuilder: (i) => i['nom']?.toString() ?? 'Bâtiment',
        subtitleBuilder: (i) => i['adresse']?.toString() ?? '',
      );
}

class InfirmerieScreen extends StatelessWidget {
  const InfirmerieScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Infirmerie — alertes',
        variant: 'staff',
        loader: () => ApiService().getAlertesDosesOmises(),
        titleBuilder: (i) => i['patient']?.toString() ?? i['titre']?.toString() ?? 'Alerte',
        subtitleBuilder: (i) => i['message']?.toString() ?? i['motif']?.toString() ?? '',
      );
}

class LaboratoryResultsScreen extends StatelessWidget {
  const LaboratoryResultsScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'Résultats laboratoire',
        variant: 'staff',
        loader: () => ApiService().getExamens(),
        titleBuilder: (i) => i['type_examen']?.toString() ?? 'Examen',
        subtitleBuilder: (i) => '${i['patient'] ?? ''} — ${i['statut']}',
      );
}

class RhScreen extends StatelessWidget {
  const RhScreen({super.key});
  @override
  Widget build(BuildContext context) => _ApiListScreen(
        title: 'RH — Personnel',
        variant: 'staff',
        loader: () => ApiService().getPersonnel(),
        titleBuilder: (i) => i['nom']?.toString() ?? i['user']?.toString() ?? 'Agent',
        subtitleBuilder: (i) => i['role']?.toString() ?? i['poste']?.toString() ?? '',
      );
}

/// Listes génériques branchées sur la même API que le frontend Vue.
class _ApiListScreen extends StatefulWidget {
  const _ApiListScreen({
    required this.title,
    required this.loader,
    required this.titleBuilder,
    required this.subtitleBuilder,
    this.variant = 'patient',
  });

  final String title;
  final Future<List<Map<String, dynamic>>> Function() loader;
  final String Function(Map<String, dynamic>) titleBuilder;
  final String Function(Map<String, dynamic>) subtitleBuilder;
  final String variant;

  @override
  State<_ApiListScreen> createState() => _ApiListScreenState();
}

class _ApiListScreenState extends State<_ApiListScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _items = await widget.loader();
    } catch (e) {
      _error = e.toString();
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.title,
      variant: widget.variant,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(children: const [SizedBox(height: 80), Center(child: Text('Aucune donnée'))])
                      : ListView.builder(
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final item = _items[i];
                            return ListTile(
                              title: Text(widget.titleBuilder(item)),
                              subtitle: Text(widget.subtitleBuilder(item)),
                            );
                          },
                        ),
                ),
    );
  }
}

/// Réexport agenda / commandes avec routes web.
typedef AgendaStaffScreen = StaffAgendaScreen;
typedef PharmacyOrdersStaffScreen = StaffPharmacyScreen;
typedef ConsultationsStaffScreen = StaffConsultationsScreen;
typedef PrescriptionsStaffScreen = StaffPrescriptionsScreen;
typedef DoctorsStaffScreen = StaffDoctorsScreen;
typedef ReportsStaffScreen = StaffReportsScreen;
typedef NotificationsStaffScreen = StaffNotificationsScreen;
typedef AuditStaffScreen = StaffAuditScreen;
typedef SettingsStaffScreen = StaffSettingsScreen;
