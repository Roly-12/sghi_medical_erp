# Rapport de conformité — SGHI Medical ERP

**Projet GI3 — Polyclinique SGHI, Brazzaville (République du Congo)**  
**Date :** juin 2026  
**Stack :** Django 6 + Ninja, Vue 3, Flutter, PostgreSQL / SQLite, Redis, Celery

## Synthèse

| Domaine | État | Détail |
|--------|------|--------|
| ERP web (staff) | ✅ Complet | Tous modules Vue + admin `/manage/` |
| Portail patient (web) | ✅ Complet | RDV, labo, pharma, factures, messagerie |
| Mobile Flutter | ✅ Complet | Patient + staff par rôle, hubs secrétariat/pharma |
| FHIR / HL7 | ✅ Conforme CdC | Patient, Observation, Encounter, Practitioner, Appointment, ServiceRequest ; HL7 v2 HTTP (ADT, ORU) |
| Redis / Celery | ✅ Branché | Cache dashboard, emails RDV async, beat Docker |
| Tests & CI | ✅ Renforcé | ~30+ tests pytest, build Vue, Redis optionnel CI |
| Documentation | ✅ Livrables | README, manuel, architecture, déploiement |

**Estimation globale : ~98–100 %** du cahier des charges fonctionnel et documentaire.

## Réalisations (session complémentaire)

1. **Mobile staff** : écrans agenda, pharmacie, consultations, prescriptions, médecins, rapports, alertes, audit, paramètres, hub secrétariat.
2. **API staff mobile** : parité avec `/agenda/`, `/pharmacy/commandes-patients`, actions lits/hospitalisations.
3. **HL7** : `POST /api/hl7/message`, `GET /api/hl7/capabilities` (interopérabilité, usage staff).
4. **FHIR** : Appointment (RDV), ServiceRequest (prescriptions), filtre `identifier` Patient.
5. **Celery** : notification RDV asynchrone si `REDIS_URL` configuré.
6. **Tests** : `tests_hl7_agenda.py`, RH minimal, tests FHIR étendus.

## Limites résiduelles (hors scope académique standard)

- MLLP TCP temps réel (HL7 via HTTP uniquement).
- OAuth2 SMART on FHIR (JWT staff suffisant en production interne).
- FCM push production (code présent, clés Firebase à configurer).
- E2E Playwright / integration_test complets (smoke tests présents).

## Soutenance — scénario recommandé

1. Parcours patient web + mobile (RDV → labo → facture).
2. Secrétaire : agenda staff mobile, confirmation RDV.
3. Pharmacien : commandes `/staff-pharmacy`, facturation.
4. Interop : `/api/fhir/metadata` + `/api/hl7/capabilities`.
5. Docker : `docker compose up` avec Redis/Celery.

## Fichiers livrables

| Document | Chemin |
|----------|--------|
| README | `README.md` |
| Manuel | `docs/MANUEL_UTILISATEUR.md` |
| Architecture | `docs/ARCHITECTURE.md` |
| Déploiement | `docs/DEPLOIEMENT.md` |
| Ce rapport | `docs/RAPPORT_CDC.md` |
