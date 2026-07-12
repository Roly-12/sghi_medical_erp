#!/usr/bin/env bash
set -euo pipefail

# Déploiement backend (Ubuntu/DigitalOcean)
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$REPO_ROOT/backend"

cd "$REPO_ROOT"
echo "Déploiement SGHI..."

# Pull latest
git pull origin main

# Backup before deployment
if [ -f "$REPO_ROOT/scripts/backup_postgres.sh" ]; then
  echo "Sauvegarde PostgreSQL avant déploiement"
  bash "$REPO_ROOT/scripts/backup_postgres.sh"
fi

# Install dependencies
source "$BACKEND_DIR/venv/bin/activate"
pip install -r "$BACKEND_DIR/requirements.txt"

# Migrations
python "$BACKEND_DIR/sghi/manage.py" migrate

# Collect static
python "$BACKEND_DIR/sghi/manage.py" collectstatic --noinput

# Run UAT smoke checks before switching traffic
if [ -f "$REPO_ROOT/scripts/run_uat_smoke.sh" ]; then
  echo "Exécution des contrôles UAT"
  bash "$REPO_ROOT/scripts/run_uat_smoke.sh"
fi

# Restart services
sudo systemctl restart gunicorn
sudo systemctl restart nginx

echo "Déploiement terminé"