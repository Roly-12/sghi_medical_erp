# Premier démarrage — correcteur / administrateur

L’application est livrée **sans aucun compte**. Après déploiement et migrations, le correcteur ouvre simplement **l’URL de l’application** dans un navigateur.

## Étape 1 — Ouvrir l’application hébergée

Exemple : `https://sghi.votre-universite.com`

Si la base est vide (aucun utilisateur), vous êtes **automatiquement redirigé** vers :

**`https://sghi.votre-universite.com/installation`**

## Étape 2 — Créer le super administrateur

Sur cette page, remplissez :

- Prénom et nom
- **Email** (servira d’identifiant de connexion)
- Mot de passe (8 caractères minimum)

Cliquez sur **« Créer le super administrateur »**.

Vous êtes connecté directement et dirigé vers le tableau de bord. Cette page **n’est plus accessible** une fois le premier compte créé.

## Étape 3 — Connexions suivantes

Utilisez **Connexion personnel** (`/login-staff`) avec l’email et le mot de passe choisis.

Un **code MFA** peut être demandé par email (si SMTP configuré sur le serveur). Sinon, consultez les logs serveur : `[SGHI MFA]`.

## Créer les autres comptes

Menu **Administration → Utilisateurs** : secrétaire, médecin, pharmacien, etc.

---

## Alternative serveur (SSH uniquement)

Si vous avez accès au serveur en ligne de commande :

```bash
cd backend/sghi
python manage.py create_super_admin
```

**Ne pas utiliser** `seed_demo_users` en production (comptes de démo avec mots de passe connus).

## Ce que vous déployez

- Base de données vide après `migrate`
- Aucun utilisateur pré-créé
- Page `/installation` active tant qu’aucun compte n’existe
