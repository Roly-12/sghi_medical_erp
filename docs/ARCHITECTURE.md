# Architecture — SGHI Medical ERP

## Vue d'ensemble

```mermaid
flowchart TB
    subgraph clients [Clients]
        Vue[Vue 3 SPA]
        Flutter[Flutter Mobile]
        Admin[Django Admin /manage]
    end
    subgraph api [Backend Django Ninja]
        API["/api/*"]
        FHIR["/api/fhir/*"]
        HL7["/api/hl7/*"]
    end
    subgraph data [Données]
        PG[(PostgreSQL)]
        Redis[(Redis)]
    end
    subgraph workers [Async]
        Celery[Celery Worker + Beat]
    end
    Vue --> API
    Flutter --> API
    Admin --> PG
    API --> PG
    API --> Redis
    Celery --> Redis
    Celery --> PG
    FHIR --> PG
    HL7 --> API
```

## Applications Django

| App | Rôle |
|-----|------|
| `clinical` | Patients, lits, hospitalisations, agenda, FHIR, HL7, mobile |
| `billing` | Factures, assurances, paiements |
| `laboratory` | Examens, résultats |
| `pharmacy` | Stock, commandes patients |
| `rh` | Personnel, planning |

## Authentification

- **Web staff** : session Django + CSRF
- **SPA / Mobile** : JWT Bearer (`/api/login`, `/api/verify-mfa`)
- **Patient** : rôle `PATIENT` + endpoints `/api/public/*`

## Cache & tâches

- `REDIS_URL` → cache dashboard + broker Celery
- Tâches : `refresh_dashboard_cache`, `send_rdv_notification`

## Sécurité

RBAC (`Role`), MFA, `AuditLog`, rate limiting middleware.
