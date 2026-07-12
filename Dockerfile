FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# 🔐 Créer un utilisateur non-root
RUN groupadd -r sghi && useradd -r -g sghi sghi

WORKDIR /app

# 🚀 Installer les dépendances
COPY backend/requirements.txt /app/backend/requirements.txt
RUN pip install --no-cache-dir -r /app/backend/requirements.txt

COPY . /app

# 📁 Créer les répertoires nécessaires
RUN mkdir -p /app/backend/sghi/logs /app/backend/sghi/media && \
    chown -R sghi:sghi /app

USER sghi

EXPOSE 8000

# ✅ Healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/api/v1/health').read()" || exit 1

CMD ["sh", "-c", "cd /app/backend/sghi && if [ \"$RESET_DATABASE_ON_START\" = \"1\" ]; then python manage.py reset_for_installation --confirm; fi && python manage.py collectstatic --noinput && python manage.py migrate --noinput && gunicorn --bind 0.0.0.0:8000 --workers 2 --timeout 120 sghi.wsgi"]
