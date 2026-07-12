import 'package:flutter/material.dart';
import '../config/app_routes.dart';

class StaffMenuItem {
  const StaffMenuItem(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

/// Accès rapide mobile — aligné sur les routes autorisées (`route_roles.dart`).
List<StaffMenuItem> staffMenuForRole(String? role) {
  const patients = StaffMenuItem('Patients', Icons.people, AppRoutes.patients);
  const agenda = StaffMenuItem('Agenda', Icons.calendar_month, AppRoutes.agenda);
  const medecinMessages = StaffMenuItem('Messages', Icons.chat, AppRoutes.medecinMessagerie);
  const lits = StaffMenuItem('Lits', Icons.bed, AppRoutes.beds);
  const labo = StaffMenuItem('Laboratoire', Icons.science, AppRoutes.laboratory);
  const hosp = StaffMenuItem('Hospitalisations', Icons.local_hospital, AppRoutes.hospitalisations);
  const factures = StaffMenuItem('Factures', Icons.receipt, AppRoutes.billing);
  const pharma = StaffMenuItem('Commandes pharma', Icons.local_pharmacy, AppRoutes.pharmacieCommandes);
  const qr = StaffMenuItem('Scanner QR', Icons.qr_code_scanner, AppRoutes.scanQr);
  const consultations = StaffMenuItem('Consultations', Icons.medical_information, AppRoutes.consultations);
  const prescriptions = StaffMenuItem('Prescriptions', Icons.medication, AppRoutes.prescriptions);
  const medecins = StaffMenuItem('Médecins', Icons.medical_services, AppRoutes.doctors);
  const rapports = StaffMenuItem('Rapports', Icons.analytics, AppRoutes.reports);
  const alertes = StaffMenuItem('Alertes', Icons.notifications, AppRoutes.notifications);
  const audit = StaffMenuItem('Audit', Icons.history, AppRoutes.audit);
  const parametres = StaffMenuItem('Paramètres', Icons.settings, AppRoutes.settings);
  const adminUsers = StaffMenuItem('Utilisateurs', Icons.admin_panel_settings, AppRoutes.adminUsers);
  const secretariat = StaffMenuItem('Secrétariat', Icons.support_agent, AppRoutes.secretariat);
  const hubPharma = StaffMenuItem('Hub pharma', Icons.local_pharmacy, AppRoutes.pharmacieHub);
  const hubBio = StaffMenuItem('Hub biologiste', Icons.biotech, AppRoutes.laboratoireHub);
  const hubLab = StaffMenuItem('Hub laborantin', Icons.hub, AppRoutes.laborantinHub);
  const hubInf = StaffMenuItem('Hub infirmier', Icons.monitor_heart, AppRoutes.infirmerieHub);
  const hubCompta = StaffMenuItem('Hub comptable', Icons.account_balance, AppRoutes.comptabiliteHub);
  const validationBio = StaffMenuItem('Validation bio', Icons.verified, AppRoutes.biologisteValidation);
  const resultatsBio = StaffMenuItem('Résultats bio', Icons.folder_open, AppRoutes.biologisteResultats);
  const samples = StaffMenuItem('Échantillons', Icons.inventory_2, AppRoutes.laborantinSamples);
  const saisieLab = StaffMenuItem('Saisie résultats', Icons.edit_note, AppRoutes.laborantinResults);
  const infirmerie = StaffMenuItem('Infirmerie', Icons.monitor_heart, AppRoutes.infirmerie);
  const paiements = StaffMenuItem('Paiements', Icons.payments, AppRoutes.comptabilitePaiements);
  const journal = StaffMenuItem('Journal', Icons.menu_book, AppRoutes.comptabiliteJournal);
  const inventairePharma = StaffMenuItem('Inventaire', Icons.inventory_2, AppRoutes.pharmacieInventaire);

  switch (role) {
    case 'PHARMACIEN':
      return [hubPharma, pharma, inventairePharma, factures, qr];
    case 'SECRETAIRE':
      return [secretariat, agenda, patients, consultations, medecins, factures, pharma, qr];
    case 'LABORANTIN':
      return [hubLab, samples, saisieLab, labo, alertes, qr];
    case 'BIOLOGISTE':
      return [hubBio, validationBio, resultatsBio, labo, alertes, qr];
    case 'MEDECIN':
      return [patients, agenda, consultations, prescriptions, labo, hosp, medecinMessages, qr];
    case 'INFIRMIER':
      return [hubInf, infirmerie, patients, hosp, lits, consultations, alertes, qr];
    case 'COMPTABLE':
      return [hubCompta, paiements, journal, factures, qr];
    case 'ADMIN':
    case 'SUPER_ADMIN':
      return [
        patients, agenda, hubPharma, labo, hosp, lits, factures,
        consultations, prescriptions, medecins, infirmerie, hubCompta,
        rapports, alertes, audit, adminUsers, parametres, qr,
      ];
    default:
      return [patients, agenda, labo, hosp, factures, qr];
  }
}

String staffRoleLabel(String? role) {
  const labels = {
    'SUPER_ADMIN': 'Super administrateur',
    'ADMIN': 'Administrateur',
    'SECRETAIRE': 'Secrétariat',
    'MEDECIN': 'Médecin',
    'INFIRMIER': 'Infirmier(ère)',
    'PHARMACIEN': 'Pharmacie',
    'LABORANTIN': 'Laboratoire',
    'BIOLOGISTE': 'Biologiste',
    'COMPTABLE': 'Comptable',
  };
  return labels[role] ?? 'Personnel hospitalier';
}
