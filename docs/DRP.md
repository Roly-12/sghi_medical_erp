# Plan de Reprise d’Activité (DRP)

## Objectif
Assurer la continuité du service SGHI Medical ERP en cas d’incident majeur, perte de base de données, corruption de fichiers ou indisponibilité du service applicatif.

## RTO / RPO
- RTO cible : 4 heures
- RPO cible : 24 heures

## Composants critiques
- Base PostgreSQL
- Redis / Celery
- Stockage des médias et documents médicaux
- Configuration d’environnement et secrets

## Procédure de sauvegarde
1. Exécuter le script de sauvegarde PostgreSQL :
   ```bash
   bash scripts/backup_postgres.sh
   ```
2. Stocker les sauvegardes dans un stockage externe chiffré.
3. Conserver au moins 7 jours de sauvegardes et 1 sauvegarde mensuelle hors site.

## Procédure de restauration
1. Vérifier l’intégrité du fichier de sauvegarde.
2. Lancer :
   ```bash
   bash scripts/restore_postgres.sh /chemin/vers/backup.sql.gz
   ```
3. Vérifier les migrations et la santé de l’API.
4. Reconstituer la configuration Redis et la stack observabilité si nécessaire.

## Tests de restauration
- Test de restauration trimestriel recommandé.
- Validation du script de restauration à chaque changement d’infrastructure majeur.
