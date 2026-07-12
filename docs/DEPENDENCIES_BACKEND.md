# Dépendances backend SGHI

## Stack principale
- Python 3.12+
- Django 5.x
- Django Ninja pour l’API REST
- PostgreSQL (production) / SQLite (développement rapide)
- Redis + Celery pour cache et tâches asynchrones
- JWT, CORS, sécurité HTTP, dotenv

## Dépendances Python
Le fichier principal est [backend/requirements.txt](../backend/requirements.txt).

### Installation
```bash
cd backend
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

### Variables d’environnement importantes
- DB_ENGINE
- DB_HOST / DB_PORT / DB_NAME / DB_USER / DB_PASSWORD
- SECRET_KEY
- DEBUG
- ALLOWED_HOSTS
- CORS_ALLOWED_ORIGINS
- REDIS_URL
- FRONTEND_URL / PUBLIC_BASE_URL

## Vérification rapide
```bash
cd backend/sghi
python manage.py check
python manage.py migrate
```
