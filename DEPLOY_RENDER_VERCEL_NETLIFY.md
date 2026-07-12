
## Hébergement cloud (Render + Vercel + Netlify)

### 1. Backend — Render

1. Pousser le dépôt sur GitHub/GitLab.
2. Render Dashboard → **New Blueprint** → sélectionner `render.yaml`.
3. Créer la base PostgreSQL + Redis + service web Docker.
4. Après le premier déploiement, noter l’URL : `https://sghi-api.onrender.com`.
5. Variables à renseigner manuellement dans Render :

| Variable | Exemple |
|----------|---------|
| `FRONTEND_URL` | `https://votre-app.vercel.app` |
| `MOBILE_URL` | `https://votre-app.netlify.app` |
| `PUBLIC_BASE_URL` | `https://sghi-api.onrender.com` |
| `CORS_ALLOWED_ORIGINS` | URLs Vercel + Netlify (séparées par des virgules) |
| `CSRF_TRUSTED_ORIGINS` | idem + URL Render |
| `EMAIL_HOST_USER` / `EMAIL_HOST_PASSWORD` | SMTP |

Générer des secrets locaux (copier dans Render si besoin) :

```bash
python scripts/generate_secrets.py
```

> **HTTPS Render** : TLS est terminé par Render. `SECURE_SSL_REDIRECT=False` évite les boucles ; `SECURE_PROXY_SSL_HEADER` est activé dans `settings.py`.

> **Médias (logos)** : le disque Render est éphémère. Pour la prod durable, prévoir S3 + `django-storages` (phase 2).

### 2. Frontend Vue — Vercel

1. Importer le dépôt, **Root Directory** : `frontend`.
2. Framework : **Vite** (détecté via `vercel.json`).
3. Variable d’environnement :

```
VITE_API_BASE_URL=https://sghi-api.onrender.com
```

4. Déployer → noter l’URL Vercel.
5. Mettre à jour `FRONTEND_URL` et `CORS_ALLOWED_ORIGINS` sur Render, redéployer l’API.

### 3. Mobile Flutter Web — Netlify

1. **Base directory** : `mobile/sghi_mobile`.
2. Build command / publish : lus depuis `netlify.toml`.
3. Variable obligatoire :

```
API_BASE_URL=https://sghi-api.onrender.com/api/v1
```

4. Déployer → noter l’URL Netlify.
5. Mettre à jour `MOBILE_URL` et `CORS_ALLOWED_ORIGINS` sur Render.

### 4. Vérification post-déploiement

```bash
curl https://sghi-api.onrender.com/api/v1/health
```

- Vue : login staff + patient sur l’URL Vercel.
- Mobile : login sur l’URL Netlify.
- Logo : upload via Paramètres admin (persistant tant que l’instance Render n’est pas recréée).

### 5. Tests avant push

```bash
cd backend/sghi
pip install -r ../requirements.txt
pytest -q
python pre_deploy_check.py   # avec REDIS_URL valide ou vide (LocMem)
```

Les tests utilisent **LocMem** par défaut (`conftest.py`). Pour tester avec Redis : `PYTEST_USE_REDIS=1 pytest`.
