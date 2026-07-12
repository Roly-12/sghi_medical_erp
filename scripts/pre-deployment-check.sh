#!/usr/bin/env bash
# 🔒 Pre-Production Security Audit & Deployment Checklist
# Usage: bash scripts/pre-deployment-check.sh

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'  # No Color

echo "🔒 SGHI Medical ERP — Pre-Deployment Security Audit"
echo "=================================================="
echo ""

ERRORS=0
WARNINGS=0

check() {
    local name="$1"
    local condition="$2"
    if eval "$condition"; then
        echo -e "${GREEN}✅${NC} $name"
    else
        echo -e "${RED}❌${NC} $name"
        ((ERRORS++))
    fi
}

warn() {
    local name="$1"
    local condition="$2"
    if eval "$condition"; then
        echo -e "${GREEN}✅${NC} $name"
    else
        echo -e "${YELLOW}⚠️${NC}  $name"
        ((WARNINGS++))
    fi
}

# --- BACKEND CHECKS ---
echo "🔐 Backend Configuration"
echo "----------------------"

check "SECRET_KEY est défini" "[ -n \"\${SECRET_KEY}\" ] && [ \"\${#SECRET_KEY}\" -gt 20 ]"
check "DEBUG=False en prod" "grep -q '^DEBUG.*False' backend/sghi/sghi/settings.py"
check "ALLOWED_HOSTS restrictif" "! grep -q \"ALLOWED_HOSTS.*'\\*'\" backend/sghi/sghi/settings.py"
check "CORS_ALLOW_ALL_ORIGINS=False" "grep -q \"CORS_ALLOW_ALL_ORIGINS = False\" backend/sghi/sghi/settings.py"
check "SECURE_SSL_REDIRECT activé" "grep -q \"SECURE_SSL_REDIRECT = True\" backend/sghi/sghi/settings.py"
check "HSTS headers activés" "grep -q \"SECURE_HSTS_SECONDS\" backend/sghi/sghi/settings.py"
check ".env.production existe" "[ -f backend/.env.production ]"
check "Logging configuré" "grep -q 'LOGGING.*=' backend/sghi/sghi/settings.py"

echo ""
echo "📦 Dependencies"
echo "---------------"

check "gunicorn installé" "grep -q 'gunicorn' backend/requirements.txt"
check "django-redis installé" "grep -q 'django-redis' backend/requirements.txt"
check "pytest configuré" "[ -f backend/sghi/pytest.ini ]"

echo ""
echo "🐳 Docker Configuration"
echo "----------------------"

check "Dockerfile: non-root user" "grep -q 'useradd.*sghi' Dockerfile"
check "Dockerfile: --no-cache-dir" "grep -q '\\-\\-no-cache-dir' Dockerfile"
check "Dockerfile: HEALTHCHECK" "grep -q 'HEALTHCHECK' Dockerfile"
check "docker-compose: networks" "grep -q 'networks:' docker-compose.yml"
check "docker-compose: health checks" "grep -c 'healthcheck:' docker-compose.yml | grep -q '[2-3]'"
warn "docker-compose: Secrets not in docker-compose" "! grep -q 'PASSWORD: postgres' docker-compose.yml"

echo ""
echo "📝 Documentation"
echo "----------------"

check "SETUP.md existe" "[ -f SETUP.md ]"
check "CORRECTIONS.md existe" "[ -f CORRECTIONS.md ]"
check "Architecture.md à jour" "[ -f docs/ARCHITECTURE.md ]"

echo ""
echo "🧪 Tests & Quality"
echo "------------------"

warn "pytest tests sont écrits" "[ -f backend/sghi/clinical/tests.py ]"
check "Middleware handles errors" "grep -q 'try:' backend/sghi/sghi/middleware.py"
check "Pagination limitée à 100" "grep -q 'page_size = min.*100' backend/sghi/sghi/pagination.py"

echo ""
echo "📊 Production Checklist"
echo "----------------------"

cat << 'EOF'

Before going live, ensure:

SECURITY
  □ All SECRET_KEY values changed from defaults
  □ Database password: 20+ chars, mixed case/numbers/symbols
  □ Redis password protected
  □ SSL/TLS certificates installed
  □ WAF rules configured (Cloudflare/AWS)
  □ Rate limiting tested
  □ CORS origins explicitly listed (no *)

DATABASE
  □ PostgreSQL user has minimal permissions
  □ Backup strategy defined (daily automated)
  □ Connection pooling configured
  □ Monitoring alerts set up

DEPLOYMENT
  □ Load balancer configured
  □ Health checks passing
  □ Logs being collected (ELK/DataDog)
  □ Monitoring alerts active
  □ Rollback plan documented

OPERATIONS
  □ On-call rotation established
  □ Incident response plan ready
  □ Database backup tested (restore procedure)
  □ Maintenance window communicated

EOF

echo ""
echo "=================================================="
echo ""

if [ $ERRORS -gt 0 ]; then
    echo -e "${RED}❌ $ERRORS critical issues found${NC}"
    echo "Fix all red items before deploying to production!"
    exit 1
elif [ $WARNINGS -gt 0 ]; then
    echo -e "${YELLOW}⚠️  $WARNINGS warnings found${NC}"
    echo "Review yellow items and confirm they're acceptable"
    exit 0
else
    echo -e "${GREEN}✅ All checks passed!${NC}"
    echo "Ready for production deployment ✨"
    exit 0
fi
