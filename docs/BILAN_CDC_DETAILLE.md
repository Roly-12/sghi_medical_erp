# Bilan détaillé — Cahier des charges ERP médical (SGHI)

**Référence produit :** SGHI (ex. SGHL dans certains documents) — Brazzaville, Congo  
**Date :** juin 2026

## Verdict global

| Question | Réponse |
|----------|---------|
| Tout est-il OK à 100 % ? | **Non** — environ **78–85 %** du CdC fonctionnel est couvert |
| Même base de données ? | **Oui** — PostgreSQL (prod) / SQLite (dev), un seul backend Django |
| Même API ? | **Oui** — `/api/` unique pour web et mobile |
| Mobile = Web visuellement ? | **Non** — Material Design vs Tailwind ; **mêmes routes et données** après alignement |
| Logo / infos site sur mobile ? | **Oui après correctif** — `GET /api/parametres` + `SiteLogo` Flutter |

---

## 1. Vision et objectifs

| Exigence | État |
|----------|------|
| Parcours patient admission → post-hospi | Partiel — hospi, factures, RDV, labo ; suivi post-op limité |
| Traçabilité immuable | Partiel — `AuditLog` ; pas immuabilité blockchain |
| Sécurité « bancaire » | Partiel — JWT, MFA, RBAC, rate limit ; pas AES-256 repos ni scan antivirus |
| Haute dispo / DRP | Documenté — pas de tests restauration automatisés |
| Gouvernance données | Partiel — archivage / anonymisation non automatisés |

---

## 2. Architecture technique

| Composant | CdC | Projet |
|-----------|-----|--------|
| Django + Ninja API | Oui | Oui |
| Vue 3 + Tailwind | Oui | Oui |
| Flutter | Oui | Oui |
| PostgreSQL ACID | Oui | Oui (Docker) |
| SMTP | Oui | Configurable `.env` |
| JWT + refresh + MFA | Oui | Oui |
| AES-256 repos / Bcrypt | Bcrypt oui ; AES repos non |
| CI/CD GitHub Actions | Oui | Oui (pytest + build Vue) |
| ELK / Grafana | CdC | Non déployé |
| Prometheus `/metrics` | CdC | Oui endpoint métriques |
| `/api/v1/` versioning | CdC | `/api/v1/health` seulement ; API principale `/api/` |

---

## 3. Fonctionnel

### A. Clinique & hospitalisation

| Fonction | Web | Mobile | API |
|----------|-----|--------|-----|
| CIM-10, consultations | Oui | Liste | Oui |
| e-ordonnance, signature | Oui | Liste | Oui |
| Bâtiment > Lit, 1 lit/1 patient | Oui | Lits + actions | Oui |
| Transferts inter-services | Oui | Non UI | Oui |
| Infirmerie, constantes, graphiques | Oui | Alertes liste | API oui, graphs non |
| Verrouillage optimiste | Partiel | — | Partiel |

### B. LIS

| Étape workflow | État |
|----------------|------|
| Commande → Publication | Oui web + API |
| Validation biologiste | Oui |
| PDF signé | Oui backend |
| Scan antivirus / MIME strict | Non |

### C. Logistique & finances

| Module | État |
|--------|------|
| Pharma lots, alertes, mouvements | Oui web ; mobile inventaire liste |
| Facturation, assurances, PDF | Oui |
| Journal comptable immuable | Partiel |

### D. RH & pilotage

| Module | État |
|--------|------|
| RBAC | Oui |
| Planning garde | Web ; mobile liste RH |
| Dashboard KPI + Redis | Oui si `REDIS_URL` |

---

## 4. Mobile patient (CdC)

| Axe | État |
|-----|------|
| RDV + créneaux | Oui |
| Email RDV | Oui (Celery si Redis) |
| Push FCM | Code présent ; clés Firebase à configurer |
| Messagerie médecin | Oui |
| Historique / PDF labo | Oui |
| Plan de soins patient | Non écran dédié |
| Rappels médicamenteux | Non |

---

## 5. Sécurité & QoS

| Exigence | État |
|----------|------|
| Audit trail complet | Oui |
| Rate limiting | Oui middleware |
| HTTPS prod | Config `DEBUG=False` |
| API < 2s, pagination | Oui patients |
| HL7 / FHIR | FHIR stub ; HL7 HTTP |
| WCAG | Partiel responsive |

---

## Logo et branding (votre remarque)

Le web charge `GET /api/parametres` au démarrage (`App.vue` → `SiteLogo.vue`).  
Le mobile fait désormais la même chose :

- `SiteSettingsService` — cache nom, logo, couleur, contacts
- `SiteLogo` / `BrandingHeader` — drawer, login, accueil
- URL logo absolue côté API (`build_absolute_uri`)

**Après mise à jour :** relancer l’app et le backend ; vérifier qu’un logo est uploadé dans **Paramètres** (`/settings` web ou `/manage/parametres/`).

---

## Pour la soutenance

1. Montrer **Paramètres** : changer logo → refresh web **et** mobile.  
2. Insister : **une API, une base**, deux clients.  
3. Assumer honnêtement les écarts : monitoring ELK, versioning API v1 complet, chiffrement repos, parité pixel-perfect UI.
