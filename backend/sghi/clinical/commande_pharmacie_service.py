"""Workflow commandes pharmacie patient : validation admin → facturation."""
from datetime import timedelta

from django.db import transaction
from django.utils import timezone

from clinical.models import CommandePatient


def serialize_commande(c: CommandePatient) -> dict:
    lignes = []
    for l in c.lignes.select_related('produit'):
        lignes.append({
            'id': l.id,
            'produit_id': l.produit_id,
            'produit': l.produit.nom,
            'quantite': l.quantite,
            'prix_unitaire': float(l.produit.prix_vente),
            'sous_total': l.sous_total,
        })
    return {
        'id': c.id,
        'patient': f'{c.patient.nom} {c.patient.prenom}',
        'patient_id': c.patient_id,
        'statut': c.statut,
        'notes': c.notes or '',
        'motif_annulation': c.motif_annulation or '',
        'montant_total': c.montant_total,
        'facture_id': c.facture_id,
        'numero_facture': c.facture.numero_facture if c.facture_id else None,
        'created_at': c.created_at.isoformat(),
        'traite_le': c.traite_le.isoformat() if c.traite_le else None,
        'lignes': lignes,
    }


@transaction.atomic
def confirmer_commande(commande: CommandePatient, user) -> CommandePatient:
    if commande.statut != 'EN_ATTENTE':
        raise ValueError('Seules les commandes en attente peuvent être confirmées')
    for l in commande.lignes.select_related('produit'):
        if l.produit.quantite_stock < l.quantite:
            raise ValueError(f'Stock insuffisant pour {l.produit.nom}')
    commande.statut = 'CONFIRME'
    commande.traite_par = user
    commande.traite_le = timezone.now()
    commande.save(update_fields=['statut', 'traite_par', 'traite_le'])
    return commande


@transaction.atomic
def annuler_commande(commande: CommandePatient, motif: str, user) -> CommandePatient:
    if commande.statut in ('FACTUREE', 'LIVREE'):
        raise ValueError('Impossible d\'annuler une commande déjà facturée ou livrée')
    if not (motif or '').strip():
        raise ValueError('Une explication est requise pour annuler la commande')
    commande.statut = 'ANNULE'
    commande.motif_annulation = motif.strip()
    commande.traite_par = user
    commande.traite_le = timezone.now()
    commande.save(update_fields=['statut', 'motif_annulation', 'traite_par', 'traite_le'])
    return commande


@transaction.atomic
def facturer_commande(commande: CommandePatient, user):
    from billing.models import Facture, LigneFacture
    from pharmacy.models import MouvementStock

    if commande.statut != 'CONFIRME':
        raise ValueError('La commande doit être confirmée avant facturation')
    if commande.facture_id:
        raise ValueError('Cette commande a déjà une facture')

    for l in commande.lignes.select_related('produit'):
        if l.produit.quantite_stock < l.quantite:
            raise ValueError(f'Stock insuffisant pour {l.produit.nom}')

    facture = Facture.objects.create(
        patient=commande.patient,
        date_echeance=timezone.now().date() + timedelta(days=30),
        notes=f'Commande pharmacie #{commande.id}',
        statut='EN_ATTENTE',
    )

    for l in commande.lignes.select_related('produit'):
        type_ligne = 'MEDICAMENT' if l.produit.categorie == 'MEDICAMENT' else 'CONSOMMABLE'
        LigneFacture.objects.create(
            facture=facture,
            type_ligne=type_ligne,
            description=l.produit.nom,
            reference_id=l.produit_id,
            quantite=l.quantite,
            prix_unitaire=l.produit.prix_vente,
        )
        MouvementStock.objects.create(
            produit=l.produit,
            type_mouvement='SORTIE',
            quantite=l.quantite,
            motif=f'Vente commande patient #{commande.id}',
            reference=facture.numero_facture,
            utilisateur=user,
        )

    commande.facture = facture
    commande.statut = 'FACTUREE'
    commande.save(update_fields=['facture', 'statut'])
    return facture
