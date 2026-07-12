# 🏗️ Recommandations d'Architecture & Bonnes Pratiques

**Dernière mise à jour:** 2026-07-07  
**Statut:** Post-audit de sécurité

---

## 📌 Principe Directeur

> **"Secure by Default"** — Les valeurs par défaut doivent être les plus restrictives et les plus sûres.

---

## 🔐 1. Sécurité Applicative

### 1.1 Authentification & Autorisation

**✅ À faire:**
- [ ] Implémenter **2FA obligatoire** pour tous les staff (MEDECIN, INFIRMIER, etc.)
- [ ] Audit trail pour tous les accès aux données sensibles (patients)
- [ ] Rate limiting par IP + par utilisateur (5 tentatives de login / 5 min)
- [ ] Session timeout auto (30 min staff, 1h patients)

**Code exemple:**
```python
# views.py
from django_ratelimit.decorators import ratelimit

@ratelimit(key='ip', rate='5/m', method='POST')
def login(request):
    # Rate limit par IP
    pass

@require_auth
def patient_detail(request, patient_id):
    # Vérifier que user ne peut voir que ses propres données
    if not is_own_patient_or_staff(request.user, patient_id):
        return 403, {"error": "Forbidden"}
```

### 1.2 Données Sensibles

**✅ À faire:**
- [ ] **Chiffrer** tous les numéros de sécu, adresses email au repos (non searchable)
- [ ] **Hash** les numéros de téléphone pour recherche
- [ ] Implémenter **Data Masking** pour les logs
- [ ] Audit logs immuables (append-only)

**Structure:**
```python
from django.db import models
from django_cryptography.fields import EncryptedCharField

class Patient(models.Model):
    # ✅ Chiffré au repos
    numero_secu = EncryptedCharField(max_length=15)
    # ✅ Hash pour recherche
    telephone_hash = models.CharField(max_length=64, db_index=True)
    # Audit
    created_at = models.DateTimeField(auto_now_add=True)
    updated_by = models.ForeignKey(User, on_delete=models.PROTECT)
```

### 1.3 API Security

**✅ À faire:**
- [ ] Implémenter **request signing** (HMAC-SHA256)
- [ ] **Content Security Policy** headers
- [ ] **SQL Injection prevention** (ORM exclusif, parameterized queries)
- [ ] Versioning strict (`/api/v1/`, `/api/v2/`)

**Middleware à ajouter:**
```python
# settings.py
MIDDLEWARE = [
    # ... existing middleware ...
    'sghi.middleware.RequestSigningMiddleware',
    'sghi.middleware.SecurityHeadersMiddleware',
]

# Exemple header
SECURE_CONTENT_SECURITY_POLICY = (
    "default-src 'self'; "
    "script-src 'self' 'unsafe-inline' cdn.jsdelivr.net; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data:; "
)
```

---

## 🚀 2. Performance & Scalabilité

### 2.1 Database Optimization

**✅ À faire:**
- [ ] Ajouter indexes sur: `patient.uuid`, `hospitalisation.statut`, `audit_log.created_at`
- [ ] Paginer TOUTES les listes (défaut page_size=25)
- [ ] `select_related()` pour ForeignKey, `prefetch_related()` pour M2M

**Pattern à généraliser:**
```python
@api.get("/hospitalisations")
def list_hospitalisations(request, page: int = 1):
    qs = (Hospitalisation.objects
        .select_related('patient', 'medecin', 'lit__chambre__service')  # 4 queries → 1
        .filter(statut='ACTIVE')
        .order_by('-date_entree')
    )
    return paginate_queryset(qs, page, 25)
```

### 2.2 Caching Strategy

**✅ À faire:**
- [ ] Cache patients par 1h (invalidate on create/update)
- [ ] Cache medecins par 24h (rarement mises à jour)
- [ ] Cache statistiques par 5 min
- [ ] Invalidation sur mutation

**Pattern:**
```python
from django.core.cache import cache

def get_patient(patient_id):
    key = f'patient:{patient_id}'
    data = cache.get(key)
    if data is None:
        data = Patient.objects.get(id=patient_id)
        cache.set(key, data, 3600)  # 1h
    return data

# Sur modification
def update_patient(patient_id, **data):
    patient = Patient.objects.get(id=patient_id)
    patient.update(**data)
    cache.delete(f'patient:{patient_id}')  # Invalidate
```

### 2.3 Queue & Background Jobs

**✅ À faire:**
- [ ] Toutes les opérations longues (export PDF, notifications) → Celery
- [ ] Timeout strict: 5min max par tâche
- [ ] Dead letter queue pour retries

**Celery task pattern:**
```python
from celery import shared_task
from django.core.mail import send_mail
import logging

logger = logging.getLogger(__name__)

@shared_task(bind=True, max_retries=3)
def send_rdv_notification(self, rdv_id):
    """Background task avec retries."""
    try:
        rdv = RdV.objects.get(id=rdv_id)
        send_mail(
            subject=f"Rappel RDV: {rdv.date}",
            message=f"Vous avez un RDV...",
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[rdv.patient.email],
        )
        logger.info(f"Notification RDV {rdv_id} envoyée")
    except Exception as exc:
        # Retry après 5, 25, 125 secondes
        self.retry(exc=exc, countdown=5 ** self.request.retries)
```

---

## 📊 3. Observabilité & Monitoring

### 3.1 Structured Logging

**✅ À faire:**
- [ ] JSON logs pour parsing centralisé
- [ ] Correlation IDs pour tracer requêtes
- [ ] Context locals pour utilisateur/requête

**Implémentation:**
```python
# middleware.py
import uuid
import json
from django.utils.deprecation import MiddlewareMixin

class CorrelationIdMiddleware(MiddlewareMixin):
    def process_request(self, request):
        request.correlation_id = str(uuid.uuid4())
        
    def process_response(self, request, response):
        response['X-Correlation-ID'] = request.correlation_id
        return response

# logger.py
import logging
import json
from django.http import request as http_request

class JSONFormatter(logging.Formatter):
    def format(self, record):
        log_data = {
            'timestamp': self.formatTime(record),
            'level': record.levelname,
            'logger': record.name,
            'message': record.getMessage(),
            'correlation_id': getattr(threading.local(), 'correlation_id', None),
        }
        return json.dumps(log_data)
```

### 3.2 Metrics & Alerting

**✅ À faire:**
- [ ] Prometheus metrics (déjà implémentées, les explorer)
- [ ] Grafana dashboards pour:
  - Requêtes/sec par endpoint
  - Latence p95, p99
  - Erreurs 5xx par minute
  - Cache hit ratio
- [ ] PagerDuty alerts sur: erreurs > 1%, latence p99 > 1s

**Métriques à ajouter:**
```python
# metrics_middleware.py (à enrichir)
from prometheus_client import Counter, Histogram, Gauge

http_requests = Counter('http_requests_total', 'Total HTTP requests', ['method', 'path', 'status'])
http_latency = Histogram('http_request_duration_seconds', 'HTTP request latency', buckets=(0.1, 0.5, 1.0, 2.5, 5.0))
cache_hits = Counter('cache_hits_total', 'Cache hits', ['cache_name'])
db_connections = Gauge('db_connections_active', 'Active DB connections')
```

### 3.3 Distributed Tracing

**✅ À faire:**
- [ ] Intégrer **Jaeger** ou **DataDog APM**
- [ ] Tracer appels inter-services (API → Redis → DB)

---

## 🧪 4. Tests & QA

### 4.1 Test Coverage

**✅ À faire:**
- [ ] Tester TOUS les endpoints (`pytest --cov`)
- [ ] Cible: 80%+ coverage sur `clinical/`, `billing/`
- [ ] Tests de sécurité: injection SQL, CSRF, XXS

**Structure:**
```
backend/sghi/
├── clinical/
│   ├── tests/
│   │   ├── test_models.py        # Unit tests
│   │   ├── test_api.py           # API integration tests
│   │   ├── test_security.py      # Security tests
│   │   └── test_performance.py   # Load tests
```

### 4.2 API Contract Testing

**✅ À faire:**
- [ ] Publier OpenAPI spec `/api/v1/docs` (déjà fait avec Ninja)
- [ ] Contract tests pour mobile/web
- [ ] Versioning: V1, V2, deprecation policy

---

## 🏢 5. Infrastructure & DevOps

### 5.1 Kubernetes Readiness

**✅ À faire:**
- [ ] Créer `k8s/` avec:
  - `deployment.yaml`
  - `service.yaml`
  - `ingress.yaml`
  - `configmap.yaml` (secrets via vault)
  
```yaml
# k8s/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sghi-backend
spec:
  replicas: 3
  selector:
    matchLabels:
      app: sghi-backend
  template:
    metadata:
      labels:
        app: sghi-backend
    spec:
      containers:
      - name: backend
        image: sghi/backend:latest
        ports:
        - containerPort: 8000
        livenessProbe:
          httpGet:
            path: /api/v1/health
            port: 8000
          initialDelaySeconds: 30
          periodSeconds: 10
        resources:
          requests:
            memory: "256Mi"
            cpu: "500m"
          limits:
            memory: "512Mi"
            cpu: "1000m"
```

### 5.2 CI/CD Pipeline

**✅ À faire:**
- [ ] GitHub Actions: lint → test → security scan → build → push

```yaml
# .github/workflows/ci.yml
name: CI/CD

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Python setup
        uses: actions/setup-python@v4
        with:
          python-version: '3.12'
      - name: Install deps
        run: pip install -r backend/requirements.txt
      - name: Run tests
        run: cd backend/sghi && pytest --cov=. --cov-fail-under=80
      - name: Security scan
        run: bandit -r backend/sghi
      - name: Lint
        run: flake8 backend/sghi --max-line-length=100
```

### 5.3 Disaster Recovery

**✅ À faire:**
- [ ] Backup automatique PostgreSQL (daily → S3/Backblaze)
- [ ] RTO: 1h, RPO: 15min
- [ ] Test restore quarterly
- [ ] Documented runbooks pour:
  - Database failure
  - Redis failure
  - Complete datacenter loss

---

## 📋 6. Checklist d'Implémentation Prioritaire

### Phase 1 (Mois 1) — Sécurité Minimale
- [ ] 2FA pour staff
- [ ] Rate limiting
- [ ] Input validation stricte
- [ ] SQL injection tests

### Phase 2 (Mois 2) — Performance
- [ ] N+1 query detection
- [ ] Redis caching strategy
- [ ] Celery background jobs
- [ ] Prometheus monitoring

### Phase 3 (Mois 3) — Prodution-Grade
- [ ] Kubernetes migration
- [ ] CI/CD pipeline
- [ ] Distributed tracing
- [ ] Disaster recovery plan

### Phase 4 (Mois 4+) — Excellence
- [ ] API versioning v2
- [ ] GraphQL exploration
- [ ] Mobile app optimization
- [ ] AI/ML features

---

## 📚 Ressources Recommandées

- **Django Best Practices**: https://docs.djangoproject.com/en/5.1/topics/security/
- **OWASP Top 10**: https://owasp.org/www-project-top-ten/
- **PostgreSQL Optimization**: https://wiki.postgresql.org/wiki/Performance_Optimization
- **Kubernetes**: https://kubernetes.io/docs/

---

**Dernière revision:** 2026-07-07  
**Revu par:** Code Review Team
