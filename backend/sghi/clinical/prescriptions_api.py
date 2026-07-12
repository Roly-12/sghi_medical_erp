from typing import List, Optional
import csv
import io

from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from ninja import Router, Schema

from clinical.models import Prescription, LignePrescription, Hospitalisation, Medecin
from pharmacy.models import ProduitPharmaceutique, MouvementStock
from sghi.api_guards import guard_prescription_staff
from sghi.api_auth import get_request_user, audit_entity_change

router = Router()


class LignePrescriptionIn(Schema):
    produit_id: int
    quantite: int
    posologie: str
    duree_jours: int


class PrescriptionIn(Schema):
    hospitalisation_id: int
    medecin_id: int
    instructions: str
    lignes: List[LignePrescriptionIn] = []


class PrescriptionOut(Schema):
    id: int
    patient: str
    medecin: str
    statut: str
    instructions: str


def _check_stock_prescription(prescription):
    for ligne in prescription.lignes.select_related("produit"):
        if ligne.produit.quantite_stock < ligne.quantite:
            return False, f"Stock insuffisant pour {ligne.produit.nom}"
    return True, None


def _decremente_stock_prescription(prescription, user, motif: str):
    """Décrémente le stock une seule fois par prescription (CdC pharmacie)."""
    if MouvementStock.objects.filter(prescription_liee=prescription).exists():
        return True, None
    for ligne in prescription.lignes.select_related("produit"):
        produit = ligne.produit
        if produit.quantite_stock < ligne.quantite:
            return False, f"Stock insuffisant pour {produit.nom}"
        MouvementStock.objects.create(
            produit=produit,
            type_mouvement="SORTIE",
            quantite=ligne.quantite,
            motif=motif,
            prescription_liee=prescription,
            utilisateur=user,
        )
    return True, None


@router.get("/prescriptions")
def list_prescriptions(
    request,
    hospitalisation_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Liste paginée des prescriptions — format {items, total, page, pages}."""
    from sghi.pagination import paginate_queryset

    _, st, body = guard_prescription_staff(request)
    if st:
        return st, body
    qs = Prescription.objects.select_related(
        "hospitalisation__patient", "medecin__user"
    ).order_by("-created_at")
    if hospitalisation_id:
        qs = qs.filter(hospitalisation_id=hospitalisation_id)
    if statut:
        qs = qs.filter(statut=statut)

    p = paginate_queryset(qs, page, page_size)
    p["items"] = [
        {
            "id": pr.id,
            "patient": str(pr.hospitalisation.patient),
            "medecin": f"Dr {pr.medecin.user.last_name}",
            "statut": pr.statut,
            "instructions": pr.instructions,
        }
        for pr in p["items"]
    ]
    return p


@router.get("/prescriptions/export")
def export_prescriptions(
    request,
    hospitalisation_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV des prescriptions"""
    _, st, body = guard_prescription_staff(request)
    if st:
        return st, body
    qs = Prescription.objects.select_related(
        "hospitalisation__patient", "medecin__user"
    ).prefetch_related("lignes__produit")
    if hospitalisation_id:
        qs = qs.filter(hospitalisation_id=hospitalisation_id)
    if statut:
        qs = qs.filter(statut=statut)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Médecin",
            "Hospitalisation",
            "Statut",
            "Instructions",
            "Date création",
            "Signature",
            "Nombre lignes",
        ]
    )

    qs = qs.order_by("-created_at")
    start = (page - 1) * page_size
    end = start + page_size
    for p in qs[start:end]:
        writer.writerow(
            [
                p.id,
                str(p.hospitalisation.patient),
                f"Dr {p.medecin.user.last_name}",
                str(p.hospitalisation.id),
                p.statut,
                p.instructions,
                p.created_at.isoformat(),
                p.signature_hash[:16] + "..." if p.signature_hash else "",
                p.lignes.count(),
            ]
        )

    filename = f"prescriptions_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.post("/prescriptions")
@transaction.atomic
def create_prescription(request, payload: PrescriptionIn):
    user, st, body = guard_prescription_staff(request)
    if st:
        return st, body
    hospitalisation = get_object_or_404(Hospitalisation, id=payload.hospitalisation_id)
    if hospitalisation.statut != "ACTIVE":
        return 400, {"success": False, "error": "Hospitalisation active requise"}

    # Validation: Vérifier que le patient a été consulté avant de créer une ordonnance
    from clinical.models import Consultation

    patient = hospitalisation.patient
    consultation_exists = Consultation.objects.filter(
        patient=patient, statut="CLOTUREE"
    ).exists()

    if not consultation_exists:
        return 400, {
            "success": False,
            "error": "Le patient doit avoir été consulté par un médecin avant de recevoir une ordonnance",
        }

    medecin = get_object_or_404(Medecin, id=payload.medecin_id)
    prescription = Prescription.objects.create(
        hospitalisation=hospitalisation,
        medecin=medecin,
        instructions=payload.instructions,
        statut="BROUILLON",
    )
    for ligne in payload.lignes:
        produit = get_object_or_404(ProduitPharmaceutique, id=ligne.produit_id)
        LignePrescription.objects.create(
            prescription=prescription,
            produit=produit,
            quantite=ligne.quantite,
            posologie=ligne.posologie,
            duree_jours=ligne.duree_jours,
        )
    audit_entity_change(
        user,
        "PRESCRIPTION_CREEE",
        "Prescription",
        prescription.id,
        None,
        {
            "hospitalisation_id": hospitalisation.id,
            "lignes": len(payload.lignes),
        },
        request,
    )
    return {"id": prescription.id, "success": True}


class SignerPrescriptionIn(Schema):
    payload: str = ""


@router.post("/prescriptions/{prescription_id}/signer")
@transaction.atomic
def signer_prescription(request, prescription_id: int, payload: SignerPrescriptionIn):
    from clinical.services import signature_ordonnance

    user, st, body = guard_prescription_staff(request)
    if st:
        return st, body
    prescription = get_object_or_404(Prescription, id=prescription_id)
    if prescription.verrouillee:
        return {"success": False, "error": "Ordonnance déjà signée et verrouillée"}
    ok, err = _check_stock_prescription(prescription)
    if not ok:
        return {"success": False, "error": err}
    medecin = prescription.medecin
    old_statut = prescription.statut
    sig = signature_ordonnance(
        prescription.id, medecin.id, payload.payload or prescription.instructions
    )
    prescription.signer(medecin, sig)
    ok, err = _decremente_stock_prescription(
        prescription,
        user,
        f"Ordonnance signée #{prescription.id}",
    )
    if not ok:
        return {"success": False, "error": err}
    audit_entity_change(
        user,
        "ORDONNANCE_SIGNEE",
        "Prescription",
        prescription.id,
        {
            "statut": old_statut,
        },
        {"statut": prescription.statut, "signature_hash": sig},
        request,
    )
    return {"success": True, "signature_hash": sig, "statut": prescription.statut}


@router.post("/prescriptions/{prescription_id}/valider")
@transaction.atomic
def valider_prescription(request, prescription_id: int):
    user, st, body = guard_prescription_staff(request)
    if st:
        return st, body
    prescription = get_object_or_404(Prescription, id=prescription_id)
    if prescription.statut == "VALIDEE":
        return {"success": False, "error": "Prescription déjà validée"}

    ok, err = _check_stock_prescription(prescription)
    if not ok:
        return {"success": False, "error": err}

    ok, err = _decremente_stock_prescription(
        prescription,
        user,
        f"Prescription validée #{prescription.id}",
    )
    if not ok:
        return {"success": False, "error": err}

    old_statut = prescription.statut
    prescription.statut = "VALIDEE"
    prescription.save(update_fields=["statut"])
    audit_entity_change(
        user,
        "PRESCRIPTION_VALIDEE",
        "Prescription",
        prescription.id,
        {
            "statut": old_statut,
        },
        {"statut": prescription.statut},
        request,
    )
    return {"success": True, "statut": prescription.statut}
