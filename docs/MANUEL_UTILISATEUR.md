# Manuel utilisateur — SGHI Medical ERP

## 1. Accès

| Profil | URL web | Application mobile |
|--------|---------|-------------------|
| Visiteur | `http://localhost:5173/` | — |
| Patient | Connexion → espace « Mon espace SGHI » | Flutter : RDV, labo, **À propos**, **Contact** |
| Personnel | `http://localhost:5173/login` ou admin `http://127.0.0.1:8000/manage/` | Dashboard selon rôle |

**Identifiants de test :** voir `README.md` ou comptes créés via `createsuperuser`.

## 2. Parcours patient (web)

1. **Accueil** : informations établissement, prise de RDV (connexion demandée à l’action).
2. **Rendez-vous** : choix du médecin, créneau, motif.
3. **Laboratoire** : consultation des examens publiés, téléchargement PDF si disponible.
4. **Facturation** : liste des factures, paiement en ligne (selon configuration).
5. **Messagerie** : échanges avec le secrétariat / soignants.

## 3. Personnel — rôles

| Rôle | Hub web principal | Mobile (accès rapide) |
|------|-------------------|------------------------|
| Secrétaire | `/secretariat` | Hub `/secretariat`, agenda `/staff-agenda`, patients, factures |
| Pharmacien | `/pharmacie-hub` | `/staff-pharmacy`, patients, prescriptions |
| Médecin / Infirmier | Dashboard | Patients, RDV, labo, hospitalisations |
| Laborantin | Labo admin + API | Laboratoire, patients |
| Admin | `/manage/` + paramètres | Tous les modules |

## 4. Administration Django (`/manage/`)

- **Patients** : dossiers, QR code, hospitalisations.
- **Facturation** : factures, encaissements, exports.
- **Laboratoire** : examens, résultats, publication patient.
- **Pharmacie** : stock, commandes, fournisseurs.
- **Paramètres** : nom du site, logo, coordonnées (synchronisés vers le frontend).

## 5. API & intégration

- Base : `http://127.0.0.1:8000/api/`
- Santé : `GET /api/health`
- FHIR : `GET /api/fhir/metadata`, `GET /api/fhir/Patient` (authentification staff requise)
- Documentation interactive : `/api/docs` (Django Ninja)

## 6. Démarrage développeur

```powershell
cd backend\sghi
..\venv\Scripts\python.exe manage.py runserver

cd frontend
npm run dev:clean

cd mobile\sghi_mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

**Docker (PostgreSQL + Redis + Celery) :**

```bash
docker compose up --build
```

## 7. Support

Pour un incident : noter l’URL, le rôle connecté et copier le message d’erreur. Contacter l’administrateur système de la polyclinique SGHI.
