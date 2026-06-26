# Guide de déploiement — SGHI Medical ERP

## Prérequis production

- Docker 24+ ou serveur Linux
- PostgreSQL 16
- Redis 7
- Nom de domaine + certificat TLS

## Variables d'environnement (`backend/.env`)

```env
DEBUG=False
DB_ENGINE=postgresql
DB_HOST=db
DB_NAME=sghi_db
DB_USER=postgres
DB_PASSWORD=<secret>
REDIS_URL=redis://redis:6379/0
ALLOWED_HOSTS=erp.sghi.cg,www.sghi.cg
CORS_ALLOWED_ORIGINS=https://erp.sghi.cg
PUBLIC_BASE_URL=https://api.sghi.cg
FRONTEND_URL=https://erp.sghi.cg
SECRET_KEY=<générer>
```

## Docker Compose

```bash
docker compose up -d --build
docker compose exec backend python manage.py migrate
docker compose exec backend python manage.py createsuperuser
```

Services : `db`, `redis`, `backend`, `celery`, `frontend`.

## Build frontend production

```bash
cd frontend
npm ci
npm run build
# Servir dist/ via Nginx ou intégration statique Django
```

## Mobile

```bash
flutter build apk --dart-define=API_BASE_URL=https://api.sghi.cg/api
```

## Sauvegardes

- PostgreSQL : `pg_dump` quotidien
- Médias : volume `uploads/`

## Monitoring

- `GET /api/health`
- `GET /api/metrics` (Prometheus)
- Logs Celery : `docker compose logs celery`
