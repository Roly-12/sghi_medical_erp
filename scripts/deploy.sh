#!/bin/bash

# Déploiement backend (Ubuntu/DigitalOcean)
echo "Déploiement SGHI..."

cd /var/www/sghi_medical_erp/backend

# Pull latest
git pull origin main

# Install dependencies
source venv/bin/activate
pip install -r requirements.txt

# Migrations
python manage.py migrate

# Collect static
python manage.py collectstatic --noinput

# Restart services
sudo systemctl restart gunicorn
sudo systemctl restart nginx

echo "Déploiement terminé"