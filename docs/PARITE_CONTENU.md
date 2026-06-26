# Parité de contenu Web ↔ Mobile (même métier, rendu différent)

Comme Facebook **site + app** : les **mêmes informations** doivent être accessibles partout ; seul le **design system** change (Tailwind / tokens SGHI côté web, Material + `SghiTheme` côté mobile).

## Principes

| Web (Vue) | Mobile (Flutter) |
|-----------|------------------|
| `style.css` tokens teal/cream | `lib/theme/sghi_theme.dart` |
| `SiteFooter.vue` + `/api/v1/parametres` | `SiteFooter` + `SiteSettingsService` |
| Routes `router/index.js` | `config/app_routes.dart` |
| API `/api/v1/` | `ApiService` base `/api/v1` |

## Espace patient — parité des écrans

| Fonction | Web | Mobile |
|----------|-----|--------|
| Accueil / KPI | `/mon-espace` | `/mon-espace` |
| RDV | `/rendez-vous` | `/rendez-vous` |
| Factures | `/billing` | `/billing` |
| Labo | `/mes-resultats` | `/mes-resultats` |
| Messagerie | `/messages` | `/messages` |
| Plan de soins + courbes | `/mon-plan-soins` | `/mon-plan-soins` |
| Rappels médicaments | API + notifications | `/rappels-medicaments` |
| Suivi post-op | API mobile | `/suivi-post-op` |
| À propos / Contact | bas menu + `/a-propos` | drawer + footer |

## Infirmerie (staff)

- Graphiques constantes : `Infirmerie.vue` + `VitalsChart.vue`
- API : `/infirmerie/constantes/.../tendances`, `/infirmerie/plans-soin/...`

## Sécurité & conformité

- Chiffrement AES-256 (Fernet) : documents médicaux uploadés
- Scan antivirus : logo + documents (`sghi/file_security.py`, ClamAV optionnel)
- Journal `AuditLog` : append-only (pas de update/delete)
- Verrouillage optimiste : champ `version` sur `Patient`, UI web `Patients.vue`

## Observabilité

`docker-compose.observability.yml` — Prometheus, Grafana, Elasticsearch, Kibana, Logstash.
