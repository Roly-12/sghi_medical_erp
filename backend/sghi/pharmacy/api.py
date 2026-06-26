"""API Pharmacie avec exports CSV"""

from ninja import Router
from datetime import datetime
from typing import List, Optional
import csv
import io
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from .models import (
    ProduitPharmaceutique,
    MouvementStock,
    CommandePharmacie,
    LigneCommande,
    Fournisseur,
)
from sghi.api_guards import guard_pharmacy_staff
from sghi.api_auth import get_request_user

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema


class ProduitOut(Schema):
    id: int
    code: str
    nom: str
    categorie: str
    quantite_stock: int
    seuil_alerte: int
    prix_achat: float
    prix_vente: float
    date_peremption: str
    est_actif: bool
    necessite_ordonnance: bool


class MouvementStockOut(Schema):
    id: int
    produit: str
    type_mouvement: str
    quantite: int
    quantite_avant: int
    quantite_apres: int
    motif: str
    reference: str
    created_at: datetime


class CommandeOut(Schema):
    id: int
    numero_commande: str
    fournisseur: str
    statut: str
    montant_total: float
    date_commande: datetime


# ========== ENDPOINTS ==========


@router.get("/produits", response=List[ProduitOut])
def list_produits(request, avec_ordonnance_seulement: bool = False):
    """Liste des produits pharmaceutiques"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    produits = ProduitPharmaceutique.objects.select_related("fournisseur").all()

    # Pour les patients, restreindre aux produits ne nécessitant pas d'ordonnance
    from sghi.api_auth import get_user_role

    user = get_request_user(request)
    role = get_user_role(user) if user else None

    if role == "PATIENT":
        # Vérifier si le patient a une ordonnance valide
        patient_profile = getattr(user, "patient_profile", None)
        if patient_profile:
            from clinical.models import Prescription

            a_ordonnance = Prescription.objects.filter(
                hospitalisation__patient=patient_profile, statut="VALIDEE"
            ).exists()
            if not a_ordonnance:
                # Pas d'ordonnance: seulement les produits sans ordonnance
                produits = produits.filter(necessite_ordonnance=False)

    return [
        {
            "id": p.id,
            "code": p.code,
            "nom": p.nom,
            "categorie": p.categorie,
            "quantite_stock": p.quantite_stock,
            "seuil_alerte": p.seuil_alerte,
            "prix_achat": float(p.prix_achat),
            "prix_vente": float(p.prix_vente),
            "date_peremption": p.date_peremption.isoformat(),
            "est_actif": p.est_actif,
            "necessite_ordonnance": p.necessite_ordonnance,
        }
        for p in produits
    ]


@router.get("/produits/export")
def export_produits(request):
    """Export CSV des produits pharmaceutiques"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    produits = ProduitPharmaceutique.objects.select_related("fournisseur").all()

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Code",
            "Nom",
            "Catégorie",
            "Quantité Stock",
            "Seuil Alerte",
            "Prix Achat",
            "Prix Vente",
            "Date Fabrication",
            "Date Péremption",
            "Fournisseur",
            "Est Actif",
            "Nécessite Ordonnance",
            "Emplacement",
        ]
    )

    for p in produits:
        writer.writerow(
            [
                p.id,
                p.code,
                p.nom,
                p.categorie,
                p.quantite_stock,
                p.seuil_alerte,
                float(p.prix_achat),
                float(p.prix_vente),
                p.date_fabrication.isoformat(),
                p.date_peremption.isoformat(),
                p.fournisseur.nom if p.fournisseur else "",
                p.est_actif,
                p.necessite_ordonnance,
                p.emplacement,
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = (
        'attachment; filename="produits_pharmacie_export.csv"'
    )
    return response


@router.get("/mouvements", response=List[MouvementStockOut])
def list_mouvements(request, produit_id: Optional[int] = None):
    """Liste des mouvements de stock"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    mouvements = MouvementStock.objects.select_related("produit", "utilisateur").all()
    if produit_id:
        mouvements = mouvements.filter(produit_id=produit_id)

    return [
        {
            "id": m.id,
            "produit": m.produit.nom,
            "type_mouvement": m.type_mouvement,
            "quantite": m.quantite,
            "quantite_avant": m.quantite_avant,
            "quantite_apres": m.quantite_apres,
            "motif": m.motif,
            "reference": m.reference,
            "created_at": m.created_at.isoformat(),
        }
        for m in mouvements[:100]
    ]


@router.get("/mouvements/export")
def export_mouvements(request, produit_id: Optional[int] = None):
    """Export CSV des mouvements de stock"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    mouvements = MouvementStock.objects.select_related("produit", "utilisateur").all()
    if produit_id:
        mouvements = mouvements.filter(produit_id=produit_id)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Produit",
            "Type Mouvement",
            "Quantité",
            "Quantité Avant",
            "Quantité Après",
            "Motif",
            "Référence",
            "Utilisateur",
            "Date",
        ]
    )

    for m in mouvements:
        writer.writerow(
            [
                m.id,
                m.produit.nom,
                m.type_mouvement,
                m.quantite,
                m.quantite_avant,
                m.quantite_apres,
                m.motif,
                m.reference,
                m.utilisateur.username if m.utilisateur else "",
                m.created_at.isoformat(),
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = (
        'attachment; filename="mouvements_stock_export.csv"'
    )
    return response


@router.get("/commandes", response=List[CommandeOut])
def list_commandes(request):
    """Liste des commandes pharmacie"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    commandes = CommandePharmacie.objects.select_related(
        "fournisseur", "utilisateur"
    ).all()
    return [
        {
            "id": c.id,
            "numero_commande": c.numero_commande,
            "fournisseur": c.fournisseur.nom,
            "statut": c.statut,
            "montant_total": float(c.montant_total),
            "date_commande": c.date_commande.isoformat(),
        }
        for c in commandes
    ]


@router.get("/commandes/export")
def export_commandes(request):
    """Export CSV des commandes pharmacie"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    commandes = CommandePharmacie.objects.select_related(
        "fournisseur", "utilisateur"
    ).all()

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Numéro Commande",
            "Fournisseur",
            "Statut",
            "Montant Total",
            "Date Commande",
            "Date Livraison Prévue",
            "Date Livraison Réelle",
            "Utilisateur",
            "Notes",
        ]
    )

    for c in commandes:
        writer.writerow(
            [
                c.id,
                c.numero_commande,
                c.fournisseur.nom,
                c.statut,
                float(c.montant_total),
                c.date_commande.isoformat(),
                c.date_livraison_prevue.isoformat() if c.date_livraison_prevue else "",
                c.date_livraison_reelle.isoformat() if c.date_livraison_reelle else "",
                c.utilisateur.username if c.utilisateur else "",
                c.notes,
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = (
        'attachment; filename="commandes_pharmacie_export.csv"'
    )
    return response


@router.get("/fournisseurs/export")
def export_fournisseurs(request):
    """Export CSV des fournisseurs"""
    _, st, body = guard_pharmacy_staff(request)
    if st:
        return st, body

    fournisseurs = Fournisseur.objects.all()

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Nom",
            "Code",
            "Contact Personne",
            "Téléphone",
            "Email",
            "Adresse",
            "Est Actif",
            "Date Création",
        ]
    )

    for f in fournisseurs:
        writer.writerow(
            [
                f.id,
                f.nom,
                f.code,
                f.contact_personne,
                f.telephone,
                f.email,
                f.adresse,
                f.est_actif,
                f.created_at.isoformat(),
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = 'attachment; filename="fournisseurs_export.csv"'
    return response
