import 'api_service.dart';

/// Charge les KPIs des hubs — mêmes sources que les *Hub.vue frontend.
class HubStatsLoader {
  HubStatsLoader._();
  static final _api = ApiService();

  static Future<Map<String, String>> secretariat() async {
    final dash = await _api.getDashboardStats();
    final totalPatients = dash.isNotEmpty ? dash.first['total_patients'] : await _api.getPatientsTotal();
    final medecins = await _api.getMedecinsStaff();
    final rdvs = await _api.getStaffRendezVous(statut: 'CONFIRME');
    final factStats = await _api.getFacturesStats();
    return {
      'patients': '$totalPatients',
      'rdv': '${rdvs.length}',
      'factures': '${factStats['en_attente'] ?? 0}',
      'medecins': '${medecins.length}',
    };
  }

  static Future<Map<String, String>> medecin() async {
    final data = await _api.getMesStatistiques();
    return {
      'mesPatients': '${data['nb_hospitalisations'] ?? 0}',
      'rdvAujourdhui': '${data['nb_rdv_ce_mois'] ?? data['nb_rdv'] ?? 0}',
      'prescriptions': '${data['nb_prescriptions'] ?? 0}',
      'consultations': '${data['nb_consultations'] ?? 0}',
    };
  }

  static Future<Map<String, String>> pharmacie() async {
    final stats = await _api.getPharmacyProductsStats();
    final commandes = await _api.getStaffCommandesPharma(statut: 'EN_ATTENTE');
    final mouvements = await _api.getPharmacyMovements();
    return {
      'produits': '${stats['total'] ?? 0}',
      'critiques': '${stats['critiques'] ?? 0}',
      'commandes': '${commandes.length}',
      'mouvements': '${mouvements.length}',
    };
  }

  static Future<Map<String, dynamic>> comptable() async {
    final factStats = await _api.getFacturesStats();
    final journal = await _api.getJournalComptable();
    final recents = await _api.getPaiementsRecents();
    num especes = 0;
    num mobile = 0;
    for (final e in journal) {
      final mode = e['mode_paiement']?.toString() ?? '';
      final m = (e['montant'] as num?) ?? 0;
      if (mode.contains('ESPECE') || mode == 'CASH') especes += m;
      if (mode.contains('MTN') || mode.contains('AIRTEL') || mode.contains('ORANGE')) mobile += m;
    }
    return {
      'stats': {
        'enAttente': '${factStats['en_attente'] ?? 0}',
        'payeesJour': '${factStats['payees_jour'] ?? factStats['payees_aujourdhui'] ?? 0}',
        'especes': especes.toStringAsFixed(0),
        'mobile': mobile.toStringAsFixed(0),
      },
      'transactions': recents,
    };
  }

  static Future<Map<String, String>> biologiste() async {
    final aValider = await _api.getExamensAValider();
    final examStats = await _api.getExamensStats();
    return {
      'aValider': '${aValider.length}',
      'valides': '${examStats['valides'] ?? 0}',
      'enAttente': '${examStats['a_valider_labo'] ?? examStats['en_attente'] ?? 0}',
      'taux': '${examStats['taux'] ?? 0}',
    };
  }

  static Future<Map<String, String>> laborantin() async {
    final data = await _api.getLaborantinKPIs();
    return {
      'en_attente': '${data['pending_samples'] ?? data['en_attente'] ?? 0}',
      'en_cours': '${data['in_progress'] ?? data['en_cours'] ?? 0}',
      'termines': '${data['completed'] ?? data['termines'] ?? 0}',
      'urgents': '${data['urgent_alerts'] ?? data['urgents'] ?? 0}',
    };
  }

  static Future<Map<String, String>> infirmier() async {
    final hosp = await _api.getActiveHospitalisations();
    final alertes = await _api.getAlertesDosesOmises();
    return {
      'patients': '${hosp.length}',
      'alertes': '${alertes.length}',
      'constantes': '—',
      'plans': '—',
    };
  }

  static Future<Map<String, String>> adminDashboard() async {
    final stats = await _api.getDashboardStats();
    final s = stats.isNotEmpty ? stats.first : <String, dynamic>{};
    return {
      'total_patients': '${s['total_patients'] ?? 0}',
      'lits_occupes': '${s['lits_occupes'] ?? 0}',
      'hospitalisations_actives': '${s['hospitalisations_actives'] ?? 0}',
      'taux_occupation': '${s['taux_occupation'] ?? 0}',
    };
  }
}
