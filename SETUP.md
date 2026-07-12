# 🏥 SGHI Medical ERP — Guide de Setup

## 📋 Prérequis

- Python 3.12+ (pour backend)
- Node.js 20+ (pour frontend)
- Docker & Docker Compose (pour déploiement)
- PostgreSQL 16+ (production)
- Redis 7+ (cache & queue)

---

## 🚀 Installation Locale (Développement)

### 1️⃣ Backend Django

```bash
cd backend
python -m venv venv
# Windows
.\venv\Scripts\activate
# macOS/Linux
source venv/bin/activate

pip install -r requirements.txt
cp sghi/.env.example sghi/.env
```

Éditer `sghi/.env`:
```env
DB_ENGINE=sqlite
DEBUG=True
```

Puis:
```bash
cd sghi
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver
```

Backend sur **http://localhost:8000**

### 2️⃣ Frontend Vue.js

```bash
cd frontend
npm install
npm run dev
```

Frontend sur **http://localhost:5173**

### 3️⃣ Optionnel: Redis & Celery

```bash
# Terminal 1: Redis
redis-server

# Terminal 2: Celery Worker
cd backend/sghi
celery -A sghi worker -l info

# Terminal 3: Celery Beat (scheduler)
celery -A sghi beat -l info
```

---

## 🐳 Déploiement Docker Compose

### Dev (SQLite + LocMem Cache)

```bash
cp backend/.env.example backend/.env
# Garder DB_ENGINE=sqlite et REDIS_URL vide

docker-compose up --build
```

Accès:
- Frontend: http://localhost:5173
- Backend: http://localhost:8000
- Admin: http://localhost:8000/manage

### Production (PostgreSQL + Redis)

```bash
cp backend/.env.production backend/.env
# Remplir tous les secrets (SECRET_KEY, DB_PASSWORD, REDIS_URL, etc.)

# Déployer en production
docker-compose -f docker-compose.yml up -d

# Migrations
docker-compose exec backend python manage.py migrate

# Créer superuser
docker-compose exec backend python manage.py createsuperuser
```

---

## 🔐 Checklist Sécurité (Production)

- [ ] `SECRET_KEY` généré aléatoirement (64 caractères min)
- [ ] `DEBUG=False` 
- [ ] `ALLOWED_HOSTS` restrictif
- [ ] `CORS_ALLOWED_ORIGINS` liste explicite
- [ ] `DB_PASSWORD` strong (20+ chars, mixte)
- [ ] `REDIS_URL` protégée (password, TLS)
- [ ] Certificats SSL/TLS configurés
- [ ] HSTS headers activés (`SECURE_HSTS_SECONDS`)
- [ ] Backups réguliers PostgreSQL
- [ ] Monitoring de logs

---

## 🧪 Tests

```bash
# Backend
cd backend/sghi
python -m pytest -v

# Frontend (si disponible)
cd frontend
npm run test
```

---

## 📊 Monitoring

### Prometheus Metrics
```
GET http://localhost:8000/api/v1/metrics
```

Inclut:
- Nombre de patients
- Hospitalisations actives
- Latence API moyenne
- Erreurs 5xx

### Health Check
```
GET http://localhost:8000/api/v1/health
```

---

## 🔧 Dépannage

### Erreur de migration PostgreSQL

```bash
docker-compose down -v  # ⚠️ Supprime les données!
docker-compose up
```

### Reset Cache Redis

```bash
docker-compose exec redis redis-cli FLUSHALL
```

### Logs Backend

```bash
docker-compose logs -f backend
```

---

## 📝 Variables d'environnement essentielles

| Variable | Dev | Prod | Notes |
|----------|-----|------|-------|
| `DEBUG` | `True` | `False` | 🔐 CRITIQUE |
| `SECRET_KEY` | Auto | Généré | 64+ chars |
| `DB_ENGINE` | `sqlite` | `postgresql` | |
| `ALLOWED_HOSTS` | `*` | Liste | 🔐 CRITIQUE |
| `CORS_ALLOW_ALL_ORIGINS` | `False` | `False` | 🔐 TOUJOURS False |
| `REDIS_URL` | Vide | `redis://...` | Cache + Queue |

---

## 📞 Support

- Documentation API: `/api/v1/docs`
- Admin Django: `/manage/`
- Logs: `backend/sghi/logs/django.log`
