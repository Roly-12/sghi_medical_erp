"""API commandes pharmacie patients — validation admin & facturation."""

from typing import List, Optional
import csv
import io

from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from ninja import Router, Schema

from clinical.models import CommandePatient
from clinical.commande_pharmacie_service import (
    serialize_commande,
    confirmer_commande,
    annuler_commande,
    facturer_commande,
)
from sghi.api_auth import require_roles, get_request_user, get_user_role

router = Router(tags=["Commandes pharmacie"])

ROLES_GESTION = ("ADMIN", "SUPER_ADMIN", "PHARMACIEN", "SECRETAIRE")
ROLES_FACTURATION = ("ADMIN", "SUPER_ADMIN", "SECRETAIRE", "PHARMACIEN")


class AnnulerCommandeIn(Schema):
    motif: str


def _serialize_facture(f):
    return {
        "id": f.id,
        "numero_facture": f.numero_facture,
        "montant_apres_reduction": float(f.montant_apres_reduction),
        "statut": f.statut,
    }


@router.get("/commandes-patients/export")
def export_commandes_patients(
    request,
    statut: Optional[str] = None,
    patient_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    _, st, body = require_roles(request, *ROLES_GESTION)
    if st:
        return st, body
    qs = CommandePatient.objects.select_related("patient", "facture").prefetch_related(
        "lignes__produit"
    )
    if statut:
        qs = qs.filter(statut=statut)
    if patient_id:
        qs = qs.filter(patient_id=patient_id)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Statut",
            "Facture",
            "Montant total",
            "Créé le",
            "Traité par",
            "Motif annulation",
        ]
    )
    qs = qs.order_by("-created_at")
    # Pagination pour l'export
    start = (page - 1) * page_size
    end = start + page_size
    for c in qs[start:end]:
        writer.writerow(
            [
                c.id,
                str(c.patient),
                c.statut,
                c.facture.numero_facture if c.facture else "",
                float(c.montant_total),
                c.created_at.isoformat(),
                c.traite_par.username if c.traite_par else "",
                c.motif_annulation,
            ]
        )
    filename = f"commandes_patients_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.get("/commandes-patients")
def list_commandes_patients(
    request,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste des commandes patients avec pagination"""
    _, st, body = require_roles(request, *ROLES_GESTION)
    if st:
        return st, body
    qs = CommandePatient.objects.select_related("patient", "facture").prefetch_related(
        "lignes__produit"
    )
    if statut:
        qs = qs.filter(statut=statut)

    # Pagination
    start = (page - 1) * page_size
    end = start + page_size
    qs = qs.order_by("-created_at")[start:end]

    return [serialize_commande(c) for c in qs]


@router.get("/commandes-patients/a-facturer")
def list_commandes_a_facturer(request):
    _, st, body = require_roles(request, *ROLES_FACTURATION)
    if st:
        return st, body
    qs = (
        CommandePatient.objects.filter(statut="CONFIRME", facture__isnull=True)
        .select_related(
            "patient",
            "facture",
        )
        .prefetch_related("lignes__produit")
    )
    return [serialize_commande(c) for c in qs.order_by("created_at")]


@router.post("/commandes-patients/{commande_id}/confirmer")
@transaction.atomic
def api_confirmer_commande(request, commande_id: int):
    user, st, body = require_roles(request, *ROLES_GESTION)
    if st:
        return st, body
    commande = get_object_or_404(CommandePatient, id=commande_id)
    try:
        confirmer_commande(commande, user)
    except ValueError as e:
        return 400, {"success": False, "error": str(e)}
    commande.refresh_from_db()
    return {
        "success": True,
        "message": "Commande confirmée",
        "commande": serialize_commande(commande),
    }


@router.post("/commandes-patients/{commande_id}/annuler")
@transaction.atomic
def api_annuler_commande(request, commande_id: int, payload: AnnulerCommandeIn):
    user, st, body = require_roles(request, *ROLES_GESTION)
    if st:
        return st, body
    commande = get_object_or_404(CommandePatient, id=commande_id)
    try:
        annuler_commande(commande, payload.motif, user)
    except ValueError as e:
        return 400, {"success": False, "error": str(e)}
    commande.refresh_from_db()
    return {
        "success": True,
        "message": "Commande annulée",
        "commande": serialize_commande(commande),
    }


@router.post("/commandes-patients/{commande_id}/facturer")
@transaction.atomic
def api_facturer_commande(request, commande_id: int):
    user, st, body = require_roles(request, *ROLES_FACTURATION)
    if st:
        return st, body
    commande = get_object_or_404(CommandePatient, id=commande_id)
    try:
        facture = facturer_commande(commande, user)
    except ValueError as e:
        return 400, {"success": False, "error": str(e)}
    commande.refresh_from_db()
    return {
        "success": True,
        "message": f"Facture {facture.numero_facture} émise",
        "facture": _serialize_facture(facture),
        "commande": serialize_commande(commande),
    }
