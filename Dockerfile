FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# 🔐 Utilisateur non-root avec répertoire home (évite erreur Gunicorn /home/sghi)
RUN groupadd -r sghi && useradd -r -g sghi -d /app -M sghi

WORKDIR /app

# 🚀 Installer les dépendances
COPY backend/requirements.txt /app/backend/requirements.txt
RUN pip install --no-cache-dir -r /app/backend/requirements.txt

COPY . /app

# 📁 Répertoires runtime (staticfiles, media, logs)
RUN mkdir -p /app/backend/sghi/staticfiles /app/backend/sghi/logs /app/backend/sghi/media && \
    chown -R sghi:sghi /app

ENV HOME=/app \
    RESET_DATABASE_ON_START=1

USER sghi

EXPOSE 8000

# ✅ Healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/api/v1/health').read()" || exit 1

CMD ["sh", "-c", "cd /app/backend/sghi && if [ \"$RESET_DATABASE_ON_START\" = \"1\" ]; then python manage.py reset_for_installation --confirm; fi && python manage.py collectstatic --noinput && python manage.py migrate --noinput && gunicorn --bind 0.0.0.0:8000 --workers 4 --worker-class gevent --worker-connections 1000 --timeout 120 sghi.wsgi"]