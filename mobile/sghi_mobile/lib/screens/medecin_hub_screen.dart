import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/api_service.dart';
import '../services/hub_stats_loader.dart';
import '../services/hub_user_context.dart';
import '../theme/sghi_theme.dart';
import '../utils/format_utils.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/hub/hub_widgets.dart';
class MedecinHubScreen extends StatefulWidget {
  const MedecinHubScreen({super.key});

  @override
  State<MedecinHubScreen> createState() => _MedecinHubScreenState();
}

class _MedecinHubScreenState extends State<MedecinHubScreen> {
  final _api = ApiService();
  HubUserContext? _user;
  Map<String, String> _stats = {};
  List<Map<String, dynamic>> _rdvs = [];
  bool _loading = true;
  bool _loadingRdv = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadingRdv = true;
    });
    final user = await HubUserContext.load();
    try {
      final results = await Future.wait([
        HubStatsLoader.medecin(),
        _api.getRendezVousPrioritaires(),
      ]);
      _stats = results[0] as Map<String, String>;
      _rdvs = results[1] as List<Map<String, dynamic>>;
    } catch (_) {
      _stats = {};
      _rdvs = [];
    }
    if (mounted) {
      setState(() {
        _user = user;
        _loading = false;
        _loadingRdv = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Espace médecin',
      variant: 'staff',
      actions: [HubProfileAction(photoUrl: _user?.photoUrl)],
      body: RoleHubBody(
        title: 'Espace médecin',
        subtitle: 'Agenda, messages patients et actes cliniques — CHU Brazzaville.',
        userName: _user?.displayName != null ? 'Dr ${_user!.displayName}' : null,
        photoUrl: _user?.photoUrl,
        roleBadge: _user?.roleBadge,
        loading: _loading,
        onRefresh: _load,
        stats: [
          HubStatItem('Mes patients', _stats['mesPatients'] ?? '0'),
          HubStatItem('RDV aujourd\'hui', _stats['rdvAujourdhui'] ?? '0', accent: SghiTheme.teal),
          HubStatItem('Prescriptions', _stats['prescriptions'] ?? '0', accent: Colors.indigo),
          HubStatItem('Consultations', _stats['consultations'] ?? '0', accent: Colors.purple),
        ],
        extraSections: [
          _rdvSection(),
          _previewSection(),
        ],
        quickLinks: const [
          HubQuickLink(route: AppRoutes.medecinAgenda, icon: Icons.calendar_month, title: 'Mes rendez-vous', desc: 'RDV qui vous sont assignés.'),
          HubQuickLink(route: AppRoutes.medecinMessagerie, icon: Icons.chat, title: 'Messages patients', desc: 'Répondre aux questions reçues.'),
          HubQuickLink(route: AppRoutes.consultations, icon: Icons.medical_services, title: 'Consultations', desc: 'Diagnostics et comptes-rendus.'),
          HubQuickLink(route: AppRoutes.prescriptions, icon: Icons.medication, title: 'Prescriptions', desc: 'Ordonnances électroniques.'),
          HubQuickLink(route: AppRoutes.patients, icon: Icons.groups, title: 'Dossiers patients', desc: 'Recherche et suivi des dossiers.'),
          HubQuickLink(route: AppRoutes.infirmerie, icon: Icons.monitor_heart, title: 'Infirmerie', desc: 'Plans de soins et constantes.'),
          HubQuickLink(route: AppRoutes.laboratory, icon: Icons.science, title: 'Laboratoire', desc: 'Demandes et résultats d\'examens.'),
          HubQuickLink(route: AppRoutes.hospitalisations, icon: Icons.local_hospital, title: 'Hospitalisations', desc: 'Admissions et sorties.'),
        ],
      ),
    );
  }

  Widget _rdvSection() {
    if (_loadingRdv) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final items = _rdvs.take(5).toList();
    return HubListSection(
      title: 'Rendez-vous à traiter',
      emptyText: 'Aucun rendez-vous en attente.\nLes nouveaux rendez-vous apparaîtront ici.',
      items: items,
      trailingAction: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(999)),
        child: Text('${_rdvs.length} en attente', style: TextStyle(fontSize: 11, color: Colors.indigo.shade700)),
      ),
      itemBuilder: (ctx, raw) {
        final rdv = raw as Map<String, dynamic>;
        final priorite = (rdv['priorite'] as num?)?.toInt() ?? 0;
        final urgent = priorite >= 10;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: urgent ? Colors.red.shade200 : Colors.yellow.shade200),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border(left: BorderSide(color: urgent ? Colors.red : Colors.amber, width: 4)),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(rdv['patient']?.toString() ?? 'Patient', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: urgent ? Colors.red.shade50 : Colors.yellow.shade50,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('Priorité $priorite', style: TextStyle(fontSize: 10, color: urgent ? Colors.red.shade700 : Colors.amber.shade800)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(FormatUtils.hubDate(rdv['date_heure']?.toString()), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                if (rdv['motif'] != null) ...[
                  const SizedBox(height: 6),
                  Text(rdv['motif'].toString(), style: const TextStyle(fontSize: 13)),
                ],
                if (rdv['raison_priorite'] != null)
                  Text('📋 ${rdv['raison_priorite']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontStyle: FontStyle.italic)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: () {
                        final pid = rdv['patient_id'];
                        Navigator.pushNamed(context, AppRoutes.consultations, arguments: {'patient_id': pid, 'rdv_id': rdv['id']});
                      },
                      icon: const Icon(Icons.medical_services, size: 16),
                      label: const Text('Consulter'),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.pushNamed(context, AppRoutes.medecinAgenda, arguments: {'rdv_id': rdv['id']}),
                      child: const Icon(Icons.visibility, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _previewSection() {
    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade300, style: BorderStyle.solid)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Aperçu du portail patient', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Consultez le site tel que le voit un patient.', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.accueil),
              icon: const Icon(Icons.visibility),
              label: const Text('Ouvrir l\'aperçu patient'),
            ),
          ],
        ),
      ),
    );
  }
}
