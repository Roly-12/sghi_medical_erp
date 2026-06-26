# SGHI Mobile (Flutter)

Application patient + personnel hospitalier pour le SGHI Medical ERP.

## Prérequis

- Flutter SDK 3.10+
- Backend Django accessible depuis l'appareil

## Configuration API

Par défaut : émulateur Android `http://10.0.2.2:8000/api/v1`, téléphone physique `http://192.168.1.83:8000/api/v1` (modifiez `API_LAN_HOST` ou `--dart-define`).

**Téléphone physique** (même réseau Wi‑Fi que le PC) :

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000/api/v1
```

Remplacez `192.168.x.x` par l'IP LAN du PC où tourne Django.

Pour les QR codes facture, configurez aussi `PUBLIC_BASE_URL` côté backend (`backend/.env`).

## Lancement

```bash
cd mobile/sghi_mobile
flutter pub get
flutter run
```

## Parcours implémentés

### Patient
- Connexion / MFA / inscription
- **Mon espace** : accueil dédié
- Rendez-vous (médecins, créneaux, historique)
- **Boutique pharmacie** + suivi commandes
- **Mes factures** (PDF authentifié, paiement mobile)
- **Résultats labo** publiés + PDF
- Messagerie médecin

### Personnel
- Dashboard KPIs + sync offline partielle
- Patients, lits, hospitalisations, labo workflow
- **Scan QR** patient (UUID) + fiche détail
- Scan lien HTTP → ouverture facture publique
- Facturation staff

## Build release

```bash
flutter build apk --dart-define=API_BASE_URL=https://votre-serveur.com/api/v1
```
