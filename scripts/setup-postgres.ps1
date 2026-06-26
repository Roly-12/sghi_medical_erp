# Crée la base PostgreSQL locale (Windows, PostgreSQL installé)
# Usage : .\scripts\setup-postgres.ps1

$ErrorActionPreference = "Stop"
$env:PGPASSWORD = "postgres"

$dbName = "sghi_db"
$dbUser = "postgres"
$dbHost = "localhost"
$dbPort = "5432"

Write-Host "=== SGHI — configuration PostgreSQL ===" -ForegroundColor Cyan

if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    Write-Host "PostgreSQL (psql) introuvable." -ForegroundColor Yellow
    Write-Host "Installez PostgreSQL 16 : https://www.postgresql.org/download/windows/"
    Write-Host "Ou installez Docker Desktop puis : docker compose -f docker-compose.db.yml up -d"
    exit 1
}

$exists = psql -h $dbHost -p $dbPort -U $dbUser -tAc "SELECT 1 FROM pg_database WHERE datname='$dbName'"
if ($exists -ne "1") {
    Write-Host "Création de la base $dbName ..."
    psql -h $dbHost -p $dbPort -U $dbUser -c "CREATE DATABASE $dbName ENCODING 'UTF8';"
} else {
    Write-Host "Base $dbName déjà présente."
}

Push-Location "$PSScriptRoot\..\backend\sghi"
Write-Host "Migrations Django ..."
python manage.py migrate --noinput
Write-Host "Terminé. Lancez : python manage.py runserver" -ForegroundColor Green
Pop-Location
