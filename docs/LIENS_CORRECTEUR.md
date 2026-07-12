# Liens correcteur — SGHI Medical ERP

> Dernière mise à jour : juillet 2026

## Accès web (production)

| Composant | URL | Rôle |
|-----------|-----|------|
| **Frontend Vue (staff + patient)** | https://sghi-medical-erp.vercel.app | Interface principale |
| **Première installation** | https://sghi-medical-erp.vercel.app/installation | Création du super admin (base vide uniquement) |
| **Connexion staff** | https://sghi-medical-erp.vercel.app/login-staff | Personnel hospitalier (MFA email) |
| **Connexion patient** | https://sghi-medical-erp.vercel.app/login | Portail patient |
| **API backend** | https://sghi-medical-erp.onrender.com/api/v1/health | Santé API |
| **Mobile web (Flutter)** | https://precious-sundae-2e2f07.netlify.app | App mobile navigateur |

## Application Android (APK)

| Fichier | Lien |
|---------|------|
| **APK release** | https://github.com/Roly-12/sghi_medical_erp/raw/main/releases/sghi-mobile.apk |

> Télécharger l’APK → autoriser « sources inconnues » → installer → se connecter (MFA si staff).

## Premier démarrage (correcteur)

1. Ouvrir **https://sghi-medical-erp.vercel.app** → redirection automatique vers `/installation` si aucun compte.
2. Créer le **super administrateur** (email + mot de passe ≥ 8 caractères).
3. Se connecter via **/login-staff** — code MFA reçu par email (SMTP configuré sur Render).

## Variables Render (CORS)

```
FRONTEND_URL=https://sghi-medical-erp.vercel.app
MOBILE_URL=https://precious-sundae-2e2f07.netlify.app
PUBLIC_BASE_URL=https://sghi-medical-erp.onrender.com
CORS_ALLOWED_ORIGINS=https://sghi-medical-erp.vercel.app,https://precious-sundae-2e2f07.netlify.app
CSRF_TRUSTED_ORIGINS=https://sghi-medical-erp.vercel.app,https://precious-sundae-2e2f07.netlify.app,https://sghi-medical-erp.onrender.com
```

## Reset base prod (sans Shell — plan Render gratuit)

**Render → votre service API → Environment → Add variable :**

| Variable | Valeur | Quand |
|----------|--------|-------|
| `RESET_DATABASE_ON_START` | `1` | Une seule fois |
| `SETUP_RESET_SECRET` | *(mot de passe fort au choix)* | Optionnel (reset via API) |

Puis **Manual Deploy** et attendre 2–3 min.

Vérifier : https://sghi-medical-erp.onrender.com/api/v1/setup/status → `{"needs_setup": true}`

Ouvrir : https://sghi-medical-erp.vercel.app/installation

**Ensuite supprimer** `RESET_DATABASE_ON_START` (et `SETUP_RESET_SECRET`) puis redéployer.

Reset via API (si `SETUP_RESET_SECRET` est défini) :

```bash
curl -X POST https://sghi-medical-erp.onrender.com/api/v1/setup/reset \
  -H "X-Setup-Reset-Secret: VOTRE_SECRET"
```

## Dépôt source

https://github.com/Roly-12/sghi_medical_erp
