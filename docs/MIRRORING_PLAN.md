# Plan d'alignement Mobile ↔ Frontend Web

## Objectif
Faire du mobile un miroir exact du frontend web (comme Facebook app vs facebook.com)

## Analyse comparative

### Vues Frontend (53 fichiers)
- About.vue ✓ (about_screen.dart)
- AdminUsers.vue ✗
- AppointmentsStaff.vue ✗
- AuditLogs.vue ✗
- Beds.vue ✓ (beds_screen.dart)
- Billing.vue ✓ (billing_screen.dart)
- BillingInvoices.vue ✗
- Consultations.vue ✗
- Contact.vue ✓ (contact_screen.dart)
- Dashboard.vue ✓ (dashboard_screen.dart)
- Doctors.vue ✓ (doctors_public_screen.dart)
- ForgotPassword.vue ✗
- HomeLanding.vue ✓ (home_landing_screen.dart)
- Hospitalisations.vue ✓ (hospitalisations_screen.dart)
- Infirmerie.vue ✗
- InfirmierHub.vue ✗
- Infrastructure.vue ✗
- LaborantinDashboard.vue ✗
- LaborantinInventory.vue ✗
- LaborantinResultsEntry.vue ✗
- LaborantinSamples.vue ✗
- LaboratoireHub.vue ✗
- Laboratory.vue ✗
- LaboratoryResults.vue ✓ (lab_results_screen.dart)
- Login.vue ✓ (login_screen.dart, staff_login_screen.dart)
- MedecinAgenda.vue ✗
- MedecinHub.vue ✗
- MedecinMessagerie.vue ✗
- Notifications.vue ✗
- PatientCarePlan.vue ✓ (patient_care_plan_screen.dart)
- PatientMessages.vue ✗
- PatientPortal.vue ✗
- Patients.vue ✓ (patients_screen.dart)
- PharmacieHub.vue ✓ (pharmacie_hub_screen.dart)
- Pharmacy.vue ✗
- PharmacyHistory.vue ✗
- PharmacyInventory.vue ✗
- PharmacyMovement.vue ✗
- PharmacyOrdersStaff.vue ✗
- PharmacySuppliers.vue ✗
- Prescriptions.vue ✗
- Register.vue ✓ (register_screen.dart)
- Reports.vue ✗
- ResetPassword.vue ✗
- RhPlanning.vue ✗
- SecretariatHub.vue ✗
- Settings.vue ✗
- StaffLogin.vue ✓ (staff_login_screen.dart)
- VerifyMFA.vue ✗

### Écrans Mobile (31 fichiers)
- about_screen.dart ✓
- appointments_screen.dart ✓
- beds_screen.dart ✓
- billing_screen.dart ✓
- contact_screen.dart ✓
- dashboard_screen.dart ✓
- doctors_public_screen.dart ✓
- home_landing_screen.dart ✓
- home_screen.dart ✓
- hospitalisations_screen.dart ✓
- lab_results_screen.dart ✓
- login_screen.dart ✓
- medication_reminders_screen.dart ✗ (mobile-only)
- messages_screen.dart ✓
- parity/ (directory) ✗ (mobile-only)
- patient_care_plan_screen.dart ✓
- patient_detail_screen.dart ✗ (mobile-only)
- patient_home_screen.dart ✗ (mobile-only)
- patient_lab_screen.dart ✗ (mobile-only)
- patient_list_screen.dart ✓
- patients_screen.dart ✓
- payement_screen.dart ✗ (mobile-only)
- pdf_viewer_screen.dart ✗ (mobile-only)
- pharmacie_hub_screen.dart ✓
- pharmacy_orders_screen.dart ✓
- pharmacy_shop_screen.dart ✗ (mobile-only)
- post_op_followup_screen.dart ✗ (mobile-only)
- register_screen.dart ✓
- scan_qr_screen.dart ✗ (mobile-only)
- staff/ (directory) ✗ (mobile-only)
- staff_login_screen.dart ✓

## Écrans manquants sur Mobile (priorité haute)

### Administration
1. **AdminUsers** - Gestion des utilisateurs administrateurs
2. **AuditLogs** - Journal d'audit
3. **Settings** - Paramètres système

### Personnel Médical
4. **MedecinHub** - Hub pour médecins
5. **MedecinAgenda** - Agenda des médecins
6. **MedecinMessagerie** - Messagerie médecins
7. **Infirmerie** - Gestion infirmerie
8. **InfirmierHub** - Hub pour infirmiers
9. **SecretariatHub** - Hub pour secrétaires

### Laboratoire
10. **LaboratoireHub** - Hub laboratoire
11. **LaborantinDashboard** - Dashboard laborantin
12. **LaborantinInventory** - Inventaire laboratoire
13. **LaborantinResultsEntry** - Saisie résultats
14. **LaborantinSamples** - Gestion échantillons
15. **Laboratory** - Gestion laboratoire

### Pharmacie
16. **Pharmacy** - Gestion pharmacie
17. **PharmacyHistory** - Historique
18. **PharmacyInventory** - Inventaire
19. **PharmacyMovement** - Mouvements de stock
20. **PharmacyOrdersStaff** - Commandes staff
21. **PharmacySuppliers.vue** - Gestion fournisseurs

### Facturation
22. **BillingInvoices** - Factures détaillées

### Infrastructure
23. **Infrastructure** - Gestion infrastructure
24. **RhPlanning** - Planning RH

### Autres
25. **Consultations** - Gestion consultations
26. **Prescriptions** - Gestion prescriptions
27. **Reports** - Rapports
28. **Notifications** - Notifications
29. **ForgotPassword** - Mot de passe oublié
30. **ResetPassword** - Réinitialisation mot de passe
31. **VerifyMFA** - Vérification MFA

## Écrans mobile-only à conserver

Ces écrans sont spécifiques au mobile et doivent être conservés:
- **medication_reminders_screen.dart** - Rappels médicaments (fonctionnalité mobile native)
- **scan_qr_screen.dart** - Scan QR code (fonctionnalité mobile native)
- **pdf_viewer_screen.dart** - Visualiseur PDF (fonctionnalité mobile native)
- **payement_screen.dart** - Paiement mobile (intégration mobile money)
- **post_op_followup_screen.dart** - Suivi post-opératoire (patient mobile)
- **patient_home_screen.dart** - Accueil patient (mobile)
- **patient_lab_screen.dart** - Lab patient (mobile)
- **parity/** - Fonctionnalités spécifiques mobile

## Plan d'action

### Phase 1: Écrans critiques (Haute priorité)
1. MedecinHub + MedecinAgenda + MedecinMessagerie
2. PharmacieHub + PharmacyInventory + PharmacyOrdersStaff
3. LaboratoireHub + LaborantinDashboard
4. Settings + Notifications

### Phase 2: Écrans importants (Moyenne priorité)
5. Consultations + Prescriptions
6. BillingInvoices
7. Infrastructure + RhPlanning
8. AdminUsers + AuditLogs

### Phase 3: Écrans secondaires (Basse priorité)
9. Infirmerie + InfirmierHub + SecretariatHub
10. Laboratory + LaborantinInventory + LaborantinResultsEntry + LaborantinSamples
11. PharmacyHistory + PharmacyMovement + PharmacySuppliers
12. ForgotPassword + ResetPassword + VerifyMFA

## Recommandations

1. **Réutiliser les composants existants** du frontend web dans le mobile
2. **Utiliser les mêmes API endpoints** pour garantir la cohérence des données
3. **Maintenir la même structure de navigation** que le web
4. **Adapter l'UI pour mobile** tout en gardant les mêmes fonctionnalités
5. **Tester chaque écran mobile** contre son équivalent web pour vérifier la parité fonctionnelle
