# Parité Web (Vue) ↔ Mobile (Flutter)

## Base unique

| Couche | Technologie |
|--------|-------------|
| API | Django Ninja — `http://HOST:8000/api/` |
| Base de données | **PostgreSQL** (prod/Docker) ou SQLite (dev) — **une seule base** |
| Auth | JWT Bearer (`/api/login`, `/api/verify-mfa`) |

Le frontend et le mobile appellent les **mêmes endpoints** (`frontend/src/api/index.js` ≈ `mobile/lib/services/api_service.dart`).

## Routes alignées

Les chemins Flutter reprennent ceux du router Vue (`lib/config/app_routes.dart`).

| Web | Mobile |
|-----|--------|
| `/accueil` | `/accueil` |
| `/a-propos` | `/a-propos` |
| `/contact` | `/contact` |
| `/medecins` | `/medecins` |
| `/rendez-vous` | `/rendez-vous` |
| `/mon-espace` | `/mon-espace` |
| `/dashboard` | `/dashboard` |
| `/pharmacie-hub` | `/pharmacie-hub` |
| `/pharmacie/inventaire` | `/pharmacie/inventaire` |
| … | … |

## Navigation

- **Web** : `Sidebar.vue` + `PatientShell.vue`
- **Mobile** : `AppDrawer` + `AppScaffold` (menu identique par rôle)

## Différences d’UI acceptables

- Mise en page responsive (cartes vs grilles)
- Scanner QR (mobile uniquement)
- Carte Google Maps : iframe web, app externe sur mobile

## Vérification

```bash
# Même backend
cd backend/sghi && python manage.py runserver

# Web
cd frontend && npm run dev

# Mobile (même API)
cd mobile/sghi_mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
