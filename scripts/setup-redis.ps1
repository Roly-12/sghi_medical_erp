# Installe et démarre Redis sur Windows (sans Docker)
# Usage : powershell -ExecutionPolicy Bypass -File scripts\setup-redis.ps1

$ErrorActionPreference = "Stop"

Write-Host "=== SGHI — Installation Redis ===" -ForegroundColor Cyan

$redisCli = Get-Command redis-cli -ErrorAction SilentlyContinue
if (-not $redisCli) {
    Write-Host "Installation via winget (Redis.Redis)..." -ForegroundColor Yellow
    winget install Redis.Redis --accept-package-agreements --accept-source-agreements
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [System.Environment]::GetEnvironmentVariable("Path", "User")
}

$ping = redis-cli ping 2>$null
if ($ping -eq "PONG") {
    Write-Host "Redis actif : PONG" -ForegroundColor Green
    exit 0
}

Write-Host "Démarrage du service Redis..." -ForegroundColor Yellow
$svc = Get-Service -Name "Redis" -ErrorAction SilentlyContinue
if ($svc) {
    if ($svc.Status -ne "Running") {
        Start-Service Redis
    }
    Start-Sleep -Seconds 2
    if ((redis-cli ping) -eq "PONG") {
        Write-Host "Service Redis démarré." -ForegroundColor Green
        exit 0
    }
}

Write-Host "Tentative redis-server en arrière-plan..." -ForegroundColor Yellow
Start-Process redis-server -WindowStyle Hidden -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
if ((redis-cli ping 2>$null) -eq "PONG") {
    Write-Host "Redis server démarré." -ForegroundColor Green
    exit 0
}

Write-Host "ERREUR: Redis inaccessible. Options :" -ForegroundColor Red
Write-Host "  1. docker compose -f docker-compose.db.yml up -d redis"
Write-Host "  2. Relancer ce script en administrateur"
exit 1
