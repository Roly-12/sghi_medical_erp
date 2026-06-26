import 'package:flutter/material.dart';
import '../config/app_routes.dart';

class StaffMenuItem {
  const StaffMenuItem(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

/// Accès rapide mobile — chemins identiques au router Vue.
List<StaffMenuItem> staffMenuForRole(String? role) {
  const patients = StaffMenuItem('Patients', Icons.people, AppRoutes.patients);
  const agenda = StaffMenuItem('Agenda', Icons.calendar_month, AppRoutes.agenda);
  const messages = StaffMenuItem('Messages', Icons.chat, AppRoutes.messages);
  const lits = StaffMenuItem('Lits', Icons.bed, AppRoutes.beds);
  const labo = StaffMenuItem('Laboratoire', Icons.science, AppRoutes.laboratory);
  const hosp = StaffMenuItem('Hospitalisations', Icons.local_hospital, AppRoutes.hospitalisations);
  const factures = StaffMenuItem('Factures', Icons.receipt, AppRoutes.billing);
  const pharma = StaffMenuItem('Pharmacie', Icons.local_pharmacy, AppRoutes.pharmacieCommandes);
  const qr = StaffMenuItem('Scanner QR', Icons.qr_code_scanner, AppRoutes.scanQr);
  const consultations = StaffMenuItem('Consultations', Icons.medical_information, AppRoutes.consultations);
  const prescriptions = StaffMenuItem('Prescriptions', Icons.medication, AppRoutes.prescriptions);
  const medecins = StaffMenuItem('Médecins', Icons.medical_services, AppRoutes.doctors);
  const rapports = StaffMenuItem('Rapports', Icons.analytics, AppRoutes.reports);
  const alertes = StaffMenuItem('Alertes', Icons.notifications, AppRoutes.notifications);
  const audit = StaffMenuItem('Audit', Icons.history, AppRoutes.audit);
  const parametres = StaffMenuItem('Paramètres', Icons.settings, AppRoutes.settings);
  const secretariat = StaffMenuItem('Secrétariat', Icons.support_agent, AppRoutes.secretariat);
  const hubPharma = StaffMenuItem('Hub pharma', Icons.local_pharmacy, AppRoutes.pharmacieHub);

  switch (role) {
    case 'PHARMACIEN':
      return [hubPharma, pharma, patients, prescriptions, qr];
    case 'SECRETAIRE':
      return [secretariat, agenda, patients, messages, factures, qr];
    case 'LABORANTIN':
    case 'BIOLOGISTE':
      return [labo, patients, qr, alertes];
    case 'MEDECIN':
      return [patients, agenda, consultations, prescriptions, labo, hosp, messages, qr];
    case 'INFIRMIER':
      return [patients, hosp, lits, consultations, messages, qr];
    case 'ADMIN':
    case 'SUPER_ADMIN':
      return [
        patients, agenda, hubPharma, labo, hosp, lits, factures,
        consultations, prescriptions, medecins, rapports, alertes, audit, parametres, qr,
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
    'BIOLOGISTE': 'Biologie',
  };
  return labels[role] ?? 'Personnel hospitalier';
}
