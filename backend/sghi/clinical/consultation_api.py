"""API consultations CIM-10, documents, transferts."""

from datetime import date
import csv
import io
from typing import List, Optional

from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from ninja import Router, Schema, File
from ninja.files import UploadedFile

from clinical.models import (
    Patient,
    Medecin,
    Hospitalisation,
    Service,
    Lit,
    CodeCIM10,
    Consultation,
    DocumentMedical,
)
from clinical.services import audit_metier
from sghi.api_auth import require_staff, get_request_user

router = Router(tags=["Consultations"])


class CIM10Out(Schema):
    id: int
    code: str
    libelle: str
    chapitre: str


class ConsultationIn(Schema):
    patient_id: int
    medecin_id: int
    hospitalisation_id: Optional[int] = None
    code_cim10_id: Optional[int] = None
    diagnostic_libre: str = ""
    motif: str = "Consultation"
    notes_cliniques: str = ""


class ConsultationOut(Schema):
    id: int
    patient: str
    medecin: str
    code_cim10: Optional[str]
    diagnostic_libre: str
    statut: str
    date_consultation: str


class TransfertIn(Schema):
    hospitalisation_id: int
    lit_destination_id: int
    service_destination_id: int
    motif: str


@router.get("/cim10", response=List[CIM10Out])
def list_cim10(request, q: str = ""):
    qs = CodeCIM10.objects.all()
    if q:
        qs = qs.filter(libelle__icontains=q) | qs.filter(code__icontains=q)
    return list(qs[:100].values("id", "code", "libelle", "chapitre"))


class CIM10In(Schema):
    code: str
    libelle: str
    chapitre: str = ""


@router.post("/cim10")
@transaction.atomic
def create_cim10(request, payload: CIM10In):
    _, st, body = require_staff(request)
    if st:
        return st, body
    c = CodeCIM10.objects.create(
        code=payload.code,
        libelle=payload.libelle,
        chapitre=payload.chapitre,
    )
    return {"id": c.id, "success": True}


@router.get("")
def list_consultations(
    request,
    patient_id: Optional[int] = None,
    medecin_id: Optional[int] = None,
    service_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste paginée des consultations — format {items, total, page, pages}."""
    from sghi.api_auth import require_staff
    from sghi.pagination import paginate_queryset

    _, st, body = require_staff(request)
    if st:
        return st, body

    qs = Consultation.objects.select_related(
        "patient", "medecin__user", "code_cim10",
        "hospitalisation__lit__chambre__service",
    ).order_by("-date_consultation")

    if patient_id:
        qs = qs.filter(patient_id=patient_id)
    if medecin_id:
        qs = qs.filter(medecin_id=medecin_id)
    if service_id:
        qs = qs.filter(hospitalisation__lit__chambre__service_id=service_id)
    if statut:
        qs = qs.filter(statut=statut)

    p = paginate_queryset(qs, page, page_size)
    p["items"] = [
        {
            "id": c.id,
            "patient": str(c.patient),
            "medecin": f"Dr {c.medecin.user.last_name}",
            "code_cim10": c.code_cim10.code if c.code_cim10 else None,
            "diagnostic_libre": c.diagnostic_libre,
            "statut": c.statut,
            "date_consultation": c.date_consultation.isoformat(),
        }
        for c in p["items"]
    ]
    return p


@router.get("/export")
def export_consultations(
    request,
    patient_id: Optional[int] = None,
    medecin_id: Optional[int] = None,
    service_id: Optional[int] = None,
    statut: Optional[str] = None,
):
    _, st, body = require_staff(request)
    if st:
        return st, body
    qs = Consultation.objects.select_related(
        "patient",
        "medecin__user",
        "code_cim10",
        "hospitalisation__lit__chambre__service",
    )
    if patient_id:
        qs = qs.filter(patient_id=patient_id)
    if medecin_id:
        qs = qs.filter(medecin_id=medecin_id)
    if service_id:
        qs = qs.filter(hospitalisation__lit__chambre__service_id=service_id)
    if statut:
        qs = qs.filter(statut=statut)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Medecin",
            "Service",
            "Motif",
            "Diagnostic libre",
            "Code CIM10",
            "Statut",
            "Date consultation",
        ]
    )
    for c in qs.order_by("-date_consultation"):
        service_name = (
            c.hospitalisation.lit.chambre.service.nom
            if c.hospitalisation
            and c.hospitalisation.lit
            and c.hospitalisation.lit.chambre
            and c.hospitalisation.lit.chambre.service
            else ""
        )
        writer.writerow(
            [
                c.id,
                str(c.patient),
                f"Dr {c.medecin.user.last_name}",
                service_name,
                c.motif,
                c.diagnostic_libre,
                c.code_cim10.code if c.code_cim10 else "",
                c.statut,
                c.date_consultation.isoformat(),
            ]
        )

    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = 'attachment; filename="consultations_export.csv"'
    return response


@router.post("")
@transaction.atomic
def create_consultation(request, payload: ConsultationIn):
    _, st, body = require_staff(request)
    if st:
        return st, body
    user = get_request_user(request)
    c = Consultation.objects.create(
        patient=get_object_or_404(Patient, id=payload.patient_id),
        medecin=get_object_or_404(Medecin, id=payload.medecin_id),
        hospitalisation_id=payload.hospitalisation_id,
        code_cim10_id=payload.code_cim10_id,
        diagnostic_libre=payload.diagnostic_libre,
        motif=payload.motif,
        notes_cliniques=payload.notes_cliniques,
    )
    audit_metier(
        user,
        "CONSULTATION_CREATE",
        "Consultation",
        c.id,
        ip=request.META.get("REMOTE_ADDR", ""),
    )
    return {"id": c.id, "success": True}


@router.post("/{consultation_id}/cloturer")
@transaction.atomic
def cloturer_consultation(request, consultation_id: int):
    _, st, body = require_staff(request)
    if st:
        return st, body
    c = get_object_or_404(Consultation, id=consultation_id)
    c.statut = "CLOTUREE"
    c.save(update_fields=["statut"])
    return {"success": True}


@router.post("/hospitalisations/{hospitalisation_id}/transfert")
@transaction.atomic
def transfert_hospitalisation(request, hospitalisation_id: int, payload: TransfertIn):
    _, st, body = require_staff(request)
    if st:
        return st, body
    hosp = get_object_or_404(Hospitalisation, id=hospitalisation_id)
    lit_dest = get_object_or_404(Lit, id=payload.lit_destination_id)
    service = get_object_or_404(Service, id=payload.service_destination_id)
    user = get_request_user(request)
    old_lit = str(hosp.lit_id)
    hosp.transferer(lit_dest, service, payload.motif, user=user)
    audit_metier(
        user, "TRANSFERT", "Hospitalisation", hosp.id, old_lit, str(lit_dest.id)
    )
    return {"success": True, "lit": lit_dest.numero}


@router.post("/documents")
def upload_document(
    request,
    patient_id: int,
    titre: str,
    type_document: str = "AUTRE",
    file: UploadedFile = File(...),
):
    _, st, body = require_staff(request)
    if st:
        return st, body
    allowed = {"application/pdf", "image/jpeg", "image/png", "image/webp"}
    if file.content_type not in allowed:
        return {"success": False, "error": "Type MIME non autorisé"}
    if file.size > 10 * 1024 * 1024:
        return {"success": False, "error": "Fichier > 10 Mo"}
    from django.core.files.base import ContentFile
    from django.conf import settings
    from sghi.file_security import scan_file_content, encrypt_bytes_at_rest

    raw = file.read()
    ok, msg = scan_file_content(raw, file.name)
    if not ok:
        return {"success": False, "error": msg}
    stored = raw
    chiffre = False
    if getattr(settings, "FILE_ENCRYPTION_AT_REST", True):
        stored = encrypt_bytes_at_rest(raw)
        chiffre = True
    enc_name = f"{file.name}.aes" if chiffre else file.name
    doc = DocumentMedical.objects.create(
        patient_id=patient_id,
        type_document=type_document,
        titre=titre,
        fichier=ContentFile(stored, name=enc_name),
        mime_type=file.content_type or "",
        taille_octets=len(stored),
        est_chiffre=chiffre,
        uploade_par=get_request_user(request),
    )
    return {"id": doc.id, "success": True}


@router.get("/documents/patient/{patient_id}")
def list_documents_patient(request, patient_id: int):
    user = get_request_user(request)
    from sghi.api_auth import get_user_role

    role = get_user_role(user)
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        if not profile or profile.id != patient_id:
            return []
    docs = DocumentMedical.objects.filter(patient_id=patient_id)
    return [
        {
            "id": d.id,
            "titre": d.titre,
            "type": d.type_document,
            "url": d.fichier.url if d.fichier else None,
            "date": d.created_at.isoformat(),
        }
        for d in docs
    ]
