# Politique de gouvernance des données

## Objectif
Définir les règles de conservation, d’accès, de traçabilité et d’anonymisation des données médicales et de la plateforme SGHI Medical ERP.

## Règles principales
- Les dossiers médicaux sont accessibles uniquement aux profils autorisés et via un audit trail.
- Les documents médicaux doivent être stockés dans un stockage sécurisé avec contrôle d’accès.
- Les exports analytiques doivent utiliser un processus d’anonymisation avant toute diffusion.
- La conservation des dossiers suit une politique interne définie par l’établissement.
- Les accès sensibles doivent être revus périodiquement.

## Procédures
- Utiliser le script d’anonymisation pour les exports analytiques :
  ```bash
  python scripts/anonymize_analytics_data.py --input export.csv --output export_anonymized.csv
  ```
- Conserver les journaux d’audit et les métadonnées documents de façon sécurisée.
- Prévoir un archivage longue durée sécurisé hors production.
