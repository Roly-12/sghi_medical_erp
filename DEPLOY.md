# Déploiement SGHI Medical ERP

## Prérequis

- Docker & Docker Compose
- Python 3.12+ (dev local)
- Node 20+ (frontend)

## Démarrage rapide (Docker)

### Option A — Bases seulement (dev local Django/Vite)

```bash
docker compose -f docker-compose.db.yml up -d
cd backend/sghi
python manage.py migrate
python manage.py runserver
```

Le fichier `backend/.env` doit contenir :
```
DB_ENGINE=postgresql
DB_HOST=localhost
DB_PORT=5432
DB_NAME=sghi_db
DB_USER=postgres
DB_PASSWORD=postgres
REDIS_URL=redis://localhost:6379/0
```

> **Déjà configuré** dans `backend/.env` du projet.

### Sans Docker (PostgreSQL natif Windows)

1. Installer [PostgreSQL 16](https://www.postgresql.org/download/windows/) (mot de passe superuser : `postgres` ou adapter `.env`)
2. Lancer : `.\scripts\setup-postgres.ps1` (crée `sghi_db` + migrations)

### Option B — Stack complète

```bash
docker compose up -d --build
```

- Backend API : http://localhost:8000/api/v1/docs
- Frontend Vue : http://localhost:5173
- PostgreSQL : localhost:5432
- Redis : localhost:6379 (cache dashboard KPIs)

## Variables d'environnement (`backend/.env`)

| Variable | Description |
|----------|-------------|
| `SECRET_KEY` | Clé Django (production) |
| `DEBUG` | `False` en production |
| `DB_ENGINE` | `postgresql` |
| `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` | Connexion PostgreSQL |
| `REDIS_URL` | `redis://localhost:6379/0` — cache dashboard |
| `EMAIL_HOST_USER`, `EMAIL_HOST_PASSWORD` | SMTP Gmail (MFA, RDV) |
| `FRONTEND_URL` | URL SPA Vue |
| `PUBLIC_BASE_URL` | URL publique backend (QR factures, scan mobile LAN) |
| `CORS_ALLOWED_ORIGINS` | Origines autorisées (prod) |
| `FERNET_KEY` | Chiffrement données sensibles |

## Hébergement cloud

Guide pas-à-pas **Render (API) + Vercel (Vue) + Netlify (Flutter web)** :
→ [DEPLOY_RENDER_VERCEL_NETLIFY.md](DEPLOY_RENDER_VERCEL_NETLIFY.md)

## Production

Avec `DEBUG=False`, le backend active automatiquement :

- Redirection HTTPS (`SECURE_SSL_REDIRECT`)
- Cookies sécurisés
- HSTS
- CORS restreint (pas de `ALLOW_ALL`)

Placez un reverse proxy (Nginx/Caddy) devant Django avec certificat TLS.

## Mobile Flutter

```bash
cd mobile/sghi_mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://VOTRE_IP_LAN:8000/api/v1
```

Pour le scan QR facture depuis un téléphone, `PUBLIC_BASE_URL` doit être l'IP LAN accessible (ex. `http://192.168.1.10:8000`).

## Sauvegardes, DRP et gouvernance

- Sauvegarde PostgreSQL : `bash scripts/backup_postgres.sh`
- Restauration PostgreSQL : `bash scripts/restore_postgres.sh /chemin/vers/backup.sql.gz`
- DRP détaillé : [docs/DRP.md](docs/DRP.md)
- Gouvernance des données : [docs/POLITIQUE_GOUVERNANCE_DONNEES.md](docs/POLITIQUE_GOUVERNANCE_DONNEES.md)

## Observabilité (ELK + Grafana)

Stack optionnelle en complément de Docker :

```bash
docker compose -f docker-compose.yml -f docker-compose.observability.yml up -d
```

| Service | URL |
|---------|-----|
| Prometheus | http://localhost:9090 |
| Grafana | http://localhost:3000 (admin / sghi) |
| Kibana | http://localhost:5601 |
| Métriques API | http://localhost:8000/api/v1/metrics |

Les logs Django sont émis en JSON (`service: sghi-api`) pour ingestion Logstash → Elasticsearch.

Variables utiles : `CLAMAV_HOST`, `FILE_ENCRYPTION_AT_REST`, `FERNET_KEY`.

## API versionnée

Préfixe unique : **`/api/v1/`**. Les anciennes URLs `/api/...` redirigent vers `/api/v1/...`. Documentation : `/api/v1/docs`.

## Tests

```bash
cd backend/sghi
pytest clinical/tests.py clinical/tests_extended.py clinical/tests_auth_security.py clinical/tests_cdc_security.py clinical/tests_mobile_api.py billing/tests.py laboratory/tests.py sghi/tests_api_smoke.py -q
python audit_endpoints.py
python pre_deploy_check.py   # Redis + audit + tests complets avant hébergement
```

## Redis (obligatoire en production)

**Docker :**
```bash
docker compose -f docker-compose.db.yml up -d redis
```

**Windows sans Docker :**
```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup-redis.ps1
```

Puis dans `backend/.env` :
```
REDIS_URL=redis://localhost:6379/0
```

Vérification : `redis-cli ping` → `PONG`

## Premier déploiement — aucun compte livré

L’application est hébergée **sans utilisateur pré-créé**.

Après `migrate`, le **correcteur ouvre l’URL de l’application** : s’il n’y a aucun compte, il est redirigé vers **`/installation`** pour créer le super administrateur (formulaire web).

Guide : [docs/PREMIER_DEMARRAGE_CORRECTEUR.md](docs/PREMIER_DEMARRAGE_CORRECTEUR.md)

Alternative SSH : `python manage.py create_super_admin`

> **Ne pas exécuter** `seed_demo_users` en production.
