FROM python:3.12-slim

# 🔐 Créer un utilisateur non-root
RUN groupadd -r sghi && useradd -r -g sghi sghi

WORKDIR /app

# 🚀 Installer les dépendances
COPY backend/requirements.txt /app/backend/requirements.txt
RUN pip install --no-cache-dir -r /app/backend/requirements.txt && \
    python -m compileall /usr/local/lib/python3.12 && \
    find /usr/local -type f -name '*.py' -delete

COPY . /app

# 📁 Créer les répertoires nécessaires
RUN mkdir -p /app/backend/sghi/logs /app/backend/sghi/media && \
    chown -R sghi:sghi /app

USER sghi

EXPOSE 8000

# ✅ Healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/api/v1/health').read()" || exit 1

CMD ["sh", "-c", "cd /app/backend/sghi && python manage.py collectstatic --noinput && python manage.py migrate --noinput && gunicorn --bind 0.0.0.0:8000 --workers 4 --timeout 30 sghi.wsgi"]
