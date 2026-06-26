"""API Hospitalisation avec exports CSV"""

from ninja import Router, Schema
from datetime import datetime
from typing import List, Optional
import csv
import io
from django.http import HttpResponse
from .models import (
    Hospitalisation,
    Lit,
    Service,
)
from .extended_models import TransfertHospitalisation
from sghi.api_guards import guard_medical_staff

router = Router()

# ========== SCHEMAS ==========


class HospitalisationOut(Schema):
    id: int
    patient: str
    lit: str
    service: str
    medecin_referent: str
    statut: str
    date_entree: datetime
    date_sortie_prevue: Optional[str]
    date_sortie: Optional[str]
    motif: str


class LitOut(Schema):
    id: int
    numero: str
    chambre: str
    service: str
    occupe: bool
    est_actif: bool


class TransfertOut(Schema):
    id: int
    hospitalisation_id: int
    lit_source: str
    lit_destination: str
    service_destination: str
    motif: str
    date_transfert: datetime


# ========== ENDPOINTS ==========


@router.get("/hospitalisations", response=List[HospitalisationOut])
def list_hospitalisations(
    request,
    patient_id: Optional[int] = None,
    service_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste des hospitalisations avec pagination"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    hospitalisations = Hospitalisation.objects.select_related(
        "patient", "lit__chambre__service", "medecin_referent__user"
    )

    if patient_id:
        hospitalisations = hospitalisations.filter(patient_id=patient_id)
    if service_id:
        hospitalisations = hospitalisations.filter(lit__chambre__service_id=service_id)
    if statut:
        hospitalisations = hospitalisations.filter(statut=statut)

    # Pagination
    start = (page - 1) * page_size
    end = start + page_size
    hospitalisations = hospitalisations.order_by("-date_entree")[start:end]

    return [
        {
            "id": h.id,
            "patient": str(h.patient),
            "lit": f"Lit {h.lit.numero}",
            "service": h.lit.chambre.service.nom if h.lit and h.lit.chambre else "",
            "medecin_referent": str(h.medecin_referent),
            "statut": h.statut,
            "date_entree": h.date_entree.isoformat(),
            "date_sortie_prevue": h.date_sortie_prevue.isoformat()
            if h.date_sortie_prevue
            else None,
            "date_sortie": h.date_sortie.isoformat() if h.date_sortie else None,
            "motif": h.motif,
        }
        for h in hospitalisations
    ]


@router.get("/hospitalisations/export")
def export_hospitalisations(
    request,
    patient_id: Optional[int] = None,
    service_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV des hospitalisations"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    hospitalisations = Hospitalisation.objects.select_related(
        "patient", "lit__chambre__service", "medecin_referent__user"
    )

    if patient_id:
        hospitalisations = hospitalisations.filter(patient_id=patient_id)
    if service_id:
        hospitalisations = hospitalisations.filter(lit__chambre__service_id=service_id)
    if statut:
        hospitalisations = hospitalisations.filter(statut=statut)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Lit",
            "Chambre",
            "Service",
            "Médecin Référent",
            "Statut",
            "Date Entrée",
            "Date Sortie Prévue",
            "Date Sortie",
            "Motif",
        ]
    )

    hospitalisations = hospitalisations.order_by("-date_entree")
    # Pagination pour l'export
    start = (page - 1) * page_size
    end = start + page_size
    for h in hospitalisations[start:end]:
        writer.writerow(
            [
                h.id,
                str(h.patient),
                f"Lit {h.lit.numero}" if h.lit else "",
                f"Chambre {h.lit.chambre.numero}" if h.lit and h.lit.chambre else "",
                h.lit.chambre.service.nom
                if h.lit and h.lit.chambre and h.lit.chambre.service
                else "",
                str(h.medecin_referent),
                h.statut,
                h.date_entree.isoformat(),
                h.date_sortie_prevue.isoformat() if h.date_sortie_prevue else "",
                h.date_sortie.isoformat() if h.date_sortie else "",
                h.motif,
            ]
        )

    filename = f"hospitalisations_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.get("/lits", response=List[LitOut])
def list_lits(
    request,
    service_id: Optional[int] = None,
    occupe: Optional[bool] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste des lits avec pagination par service"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    lits = Lit.objects.select_related("chambre__service").filter(est_actif=True)

    if service_id:
        lits = lits.filter(chambre__service_id=service_id)
    if occupe is not None:
        lits = lits.filter(occupe=occupe)

    # Pagination
    start = (page - 1) * page_size
    end = start + page_size
    lits = lits.order_by("chambre__service__nom", "chambre__numero", "numero")[
        start:end
    ]

    return [
        {
            "id": lit.id,
            "numero": lit.numero,
            "chambre": f"Chambre {lit.chambre.numero}" if lit.chambre else "",
            "service": lit.chambre.service.nom
            if lit.chambre and lit.chambre.service
            else "",
            "occupe": lit.occupe,
            "est_actif": lit.est_actif,
        }
        for lit in lits
    ]


@router.get("/lits/export")
def export_lits(
    request,
    service_id: Optional[int] = None,
    occupe: Optional[bool] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV des lits par service"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    lits = Lit.objects.select_related("chambre__service").filter(est_actif=True)

    if service_id:
        lits = lits.filter(chambre__service_id=service_id)
    if occupe is not None:
        lits = lits.filter(occupe=occupe)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        ["ID", "Numéro Lit", "Chambre", "Service", "Bâtiment", "Occupé", "Actif"]
    )

    lits = lits.order_by("chambre__service__nom", "chambre__numero", "numero")
    # Pagination pour l'export
    start = (page - 1) * page_size
    end = start + page_size
    for lit in lits[start:end]:
        writer.writerow(
            [
                lit.id,
                lit.numero,
                f"Chambre {lit.chambre.numero}" if lit.chambre else "",
                lit.chambre.service.nom if lit.chambre and lit.chambre.service else "",
                lit.chambre.service.batiment.nom
                if lit.chambre and lit.chambre.service and lit.chambre.service.batiment
                else "",
                "Oui" if lit.occupe else "Non",
                "Oui" if lit.est_actif else "Non",
            ]
        )

    filename = f"lits_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.get("/transferts", response=List[TransfertOut])
def list_transferts(
    request,
    hospitalisation_id: Optional[int] = None,
    service_destination_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste des transferts avec pagination"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    transferts = TransfertHospitalisation.objects.select_related(
        "hospitalisation__patient",
        "lit_source__chambre__service",
        "lit_destination__chambre__service",
        "service_destination",
        "effectue_par",
    )

    if hospitalisation_id:
        transferts = transferts.filter(hospitalisation_id=hospitalisation_id)
    if service_destination_id:
        transferts = transferts.filter(service_destination_id=service_destination_id)

    # Pagination
    start = (page - 1) * page_size
    end = start + page_size
    transferts = transferts.order_by("-created_at")[start:end]

    return [
        {
            "id": t.id,
            "hospitalisation_id": t.hospitalisation_id,
            "lit_source": f"Lit {t.lit_source.numero}" if t.lit_source else "",
            "lit_destination": f"Lit {t.lit_destination.numero}"
            if t.lit_destination
            else "",
            "service_destination": t.service_destination.nom
            if t.service_destination
            else "",
            "motif": t.motif,
            "date_transfert": t.created_at.isoformat(),
        }
        for t in transferts
    ]


@router.get("/transferts/export")
def export_transferts(
    request,
    hospitalisation_id: Optional[int] = None,
    service_destination_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV des transferts"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    transferts = TransfertHospitalisation.objects.select_related(
        "hospitalisation__patient",
        "lit_source__chambre__service",
        "lit_destination__chambre__service",
        "service_destination",
        "effectue_par",
    )

    if hospitalisation_id:
        transferts = transferts.filter(hospitalisation_id=hospitalisation_id)
    if service_destination_id:
        transferts = transferts.filter(service_destination_id=service_destination_id)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Hospitalisation ID",
            "Lit Source",
            "Service Source",
            "Lit Destination",
            "Service Destination",
            "Motif",
            "Effectué Par",
            "Date Transfert",
        ]
    )

    transferts = transferts.order_by("-created_at")
    # Pagination pour l'export
    start = (page - 1) * page_size
    end = start + page_size
    for t in transferts[start:end]:
        writer.writerow(
            [
                t.id,
                str(t.hospitalisation.patient) if t.hospitalisation else "",
                t.hospitalisation_id,
                f"Lit {t.lit_source.numero}" if t.lit_source else "",
                t.lit_source.chambre.service.nom
                if t.lit_source
                and t.lit_source.chambre
                and t.lit_source.chambre.service
                else "",
                f"Lit {t.lit_destination.numero}" if t.lit_destination else "",
                t.service_destination.nom if t.service_destination else "",
                t.motif,
                t.effectue_par.username if t.effectue_par else "",
                t.created_at.isoformat(),
            ]
        )

    filename = f"transferts_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.get("/services/export")
def export_services(request):
    """Export CSV des services"""
    _, st, body = guard_medical_staff(request)
    if st:
        return st, body

    services = Service.objects.select_related("batiment").all()

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(["ID", "Nom Service", "Bâtiment", "Adresse Bâtiment"])

    for s in services:
        writer.writerow(
            [
                s.id,
                s.nom,
                s.batiment.nom if s.batiment else "",
                s.batiment.adresse if s.batiment else "",
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = 'attachment; filename="services_export.csv"'
    return response
