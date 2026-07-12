# backend/sghi/billing/api.py
from ninja import Router, Schema
from ninja.errors import HttpError
from datetime import datetime, date
from typing import List, Optional
from decimal import Decimal
import csv
import io
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from django.db.models import Sum
from .models import Facture, Assurance, Paiement, LigneFacture, PatientAssurance
from clinical.models import Patient, Hospitalisation

router = Router()


@router.get("/patients/{patient_id}/eligibility")
def get_patient_billing_eligibility(request, patient_id: int):
    from sghi.api_auth import require_staff

    _, st, body = require_staff(request)
    if st:
        return st, body
    get_object_or_404(Patient, id=patient_id)
    from billing.services import eligibility_payload

    return eligibility_payload(patient_id)


# ========== SCHEMAS ==========
class AssuranceSchema(Schema):
    nom: str
    code: str
    taux_reduction: float
    contact: str
    telephone: str
    email: str


class AssuranceOut(Schema):
    id: int
    nom: str
    code: str
    taux_reduction: float
    contact: str
    telephone: str
    email: str
    est_actif: bool


class FactureSchema(Schema):
    patient_id: int
    hospitalisation_id: Optional[int] = None
    date_echeance: date
    notes: str = ""


class FactureOut(Schema):
    id: int
    numero_facture: str
    patient: str
    patient_id: int
    montant_total: float
    montant_apres_reduction: float
    reduction_appliquee: float
    montant_restant: float
    est_soldee: bool
    telechargement_autorise: bool
    statut: str
    date_creation: datetime
    date_echeance: date
    notes: str = ""
    commande_pharmacie_id: Optional[int] = None


class LigneFactureSchema(Schema):
    facture_id: int
    type_ligne: str
    description: str
    quantite: int
    prix_unitaire: float


class PaiementSchema(Schema):
    facture_id: int
    montant: float
    mode_paiement: str
    reference: str = ""
    code_confirmation: Optional[str] = None
    payment_details: Optional[dict] = None


class PaiementOut(Schema):
    id: int
    montant: float
    mode_paiement: str
    reference: str
    date_paiement: datetime
    est_valide: bool


class PatientAssuranceIn(Schema):
    patient_id: int
    assurance_id: int
    numero_affiliation: str
    date_debut: date


class PaiementFactureIn(Schema):
    montant: float
    mode_paiement: str
    reference: str = ""
    code_confirmation: Optional[str] = None
    payment_details: Optional[dict] = None


@router.get("/patient-assurances")
def get_patient_assurances(request, patient_id: Optional[int] = None):
    from sghi.api_guards import guard_billing

    _, st, body = guard_billing(request)
    if st:
        return st, body
    qs = PatientAssurance.objects.filter(est_active=True).select_related(
        "patient", "assurance"
    )
    if patient_id:
        qs = qs.filter(patient_id=patient_id)
    return [
        {
            "id": pa.id,
            "patient_id": pa.patient_id,
            "patient": str(pa.patient),
            "assurance": pa.assurance.nom,
            "taux_reduction": float(pa.assurance.taux_reduction),
            "numero_affiliation": pa.numero_affiliation,
        }
        for pa in qs
    ]


@router.post("/patient-assurances")
def create_patient_assurance(request, payload: PatientAssuranceIn):
    from sghi.api_guards import guard_billing

    _, st, body = guard_billing(request)
    if st:
        return st, body
    patient = get_object_or_404(Patient, id=payload.patient_id)
    assurance = get_object_or_404(Assurance, id=payload.assurance_id)
    pa = PatientAssurance.objects.create(
        patient=patient,
        assurance=assurance,
        numero_affiliation=payload.numero_affiliation,
        date_debut=payload.date_debut,
        est_active=True,
    )
    return {"id": pa.id, "success": True}


@router.get("/assurances", response=List[AssuranceOut])
def get_assurances(request):
    from sghi.api_auth import require_auth

    _, st, body = require_auth(request)
    if st:
        return st, body
    assurances = Assurance.objects.filter(est_actif=True)
    return list(assurances.values())


@router.post("/assurances")
def create_assurance(request, payload: AssuranceSchema):
    from sghi.api_guards import guard_billing

    _, st, body = guard_billing(request)
    if st:
        return st, body
    assurance = Assurance.objects.create(
        nom=payload.nom,
        code=payload.code,
        taux_reduction=payload.taux_reduction,
        contact=payload.contact,
        telephone=payload.telephone,
        email=payload.email,
    )
    return {"id": assurance.id, "success": True}


# ========== ENDPOINTS FACTURES ==========
@router.get("/factures/export")
def export_factures(
    request,
    patient_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    from sghi.api_auth import get_user_role, require_auth

    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user)
    factures = Facture.objects.select_related("patient")
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        if not profile:
            raise HttpError(403, "Accès refusé")
        factures = factures.filter(patient_id=profile.id)
    elif patient_id:
        factures = factures.filter(patient_id=patient_id)
    if statut:
        factures = factures.filter(statut=statut)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Numéro facture",
            "Patient",
            "Montant total",
            "Montant après réduction",
            "Montant restant",
            "Est soldée",
            "Statut",
            "Date création",
            "Date échéance",
        ]
    )
    factures = factures.order_by("-date_creation")
    # Pagination pour l'export
    start = (page - 1) * page_size
    end = start + page_size
    for f in factures[start:end]:
        writer.writerow(
            [
                f.id,
                f.numero_facture,
                f"{f.patient.nom} {f.patient.prenom}",
                float(f.montant_total),
                float(f.montant_apres_reduction),
                float(f.montant_restant()),
                f.est_soldee(),
                f.statut,
                f.date_creation.isoformat(),
                f.date_echeance.isoformat(),
            ]
        )
    filename = f"factures_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@router.get("/factures")
def get_factures(request, patient_id: Optional[int] = None, statut: Optional[str] = None, page: int = 1, page_size: int = 25):
    from sghi.api_auth import get_user_role, require_auth
    from sghi.pagination import paginate_queryset

    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user) if user else None

    factures = Facture.objects.select_related("patient").prefetch_related(
        "commande_pharmacie"
    ).order_by("-date_creation")
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None) if user else None
        if not profile:
            return {"items": [], "page": 1, "page_size": page_size, "total": 0, "pages": 0}
        factures = factures.filter(patient_id=profile.id)
    elif patient_id:
        factures = factures.filter(patient_id=patient_id)
    if statut:
        factures = factures.filter(statut=statut)

    def _serialize_facture(f):
        cmd = getattr(f, "commande_pharmacie", None)
        soldee = f.est_soldee()
        return {
            "id": f.id,
            "numero_facture": f.numero_facture,
            "patient": f"{f.patient.nom} {f.patient.prenom}",
            "patient_id": f.patient.id,
            "montant_total": float(f.montant_total),
            "montant_apres_reduction": float(f.montant_apres_reduction),
            "reduction_appliquee": float(f.reduction_appliquee),
            "montant_restant": float(f.montant_restant()),
            "est_soldee": soldee,
            "telechargement_autorise": soldee,
            "statut": f.statut,
            "date_creation": f.date_creation,
            "date_echeance": f.date_echeance,
            "notes": f.notes or "",
            "commande_pharmacie_id": cmd.id if cmd else None,
        }

    p = paginate_queryset(factures, page, page_size)
    p["items"] = [_serialize_facture(f) for f in p["items"]]
    return p


@router.get("/factures/stats")
def get_factures_stats(request, patient_id: Optional[int] = None):
    """Statistiques globales de facturation (total, en attente, payées, CA),
    calculées côté base de données — évite de charger toutes les factures
    côté client juste pour ces chiffres (utilisé par Billing.vue).
    IMPORTANT : doit être déclaré avant /factures/{facture_id} ci-dessous,
    sinon Ninja interprète 'stats' comme une valeur de facture_id."""
    from sghi.api_auth import get_user_role, require_auth
    from django.db.models import Sum

    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user) if user else None

    qs = Facture.objects.all()
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None) if user else None
        if not profile:
            return {"total_factures": 0, "en_attente": 0, "payees": 0, "ca": 0}
        qs = qs.filter(patient_id=profile.id)
    elif patient_id:
        qs = qs.filter(patient_id=patient_id)

    total = qs.count()
    en_attente = qs.filter(statut__in=["EN_ATTENTE", "PARTIELLEMENT_PAYEE"]).count()
    payees_qs = qs.filter(statut="PAYEE")
    payees = payees_qs.count()
    ca = payees_qs.aggregate(v=Sum("montant_apres_reduction"))["v"] or 0
    from django.utils import timezone
    today = timezone.localdate()
    payees_aujourdhui = payees_qs.filter(date_creation__date=today).count()
    return {
        "total_factures": total,
        "en_attente": en_attente,
        "payees": payees,
        "payees_aujourdhui": payees_aujourdhui,
        "ca": float(ca),
    }


@router.get("/factures/{facture_id}")
def get_facture(request, facture_id: int):
    from sghi.api_auth import get_request_user, get_user_role, require_auth

    user, st, body = require_auth(request)
    if st:
        return st, body
    f = get_object_or_404(
        Facture.objects.select_related("patient").prefetch_related(
            "commande_pharmacie",
            "lignes",
            "paiements",
        ),
        id=facture_id,
    )
    user = get_request_user(request)
    if user:
        role = get_user_role(user)
        if role == "PATIENT":
            profile = getattr(user, "patient_profile", None)
            if not profile or f.patient_id != profile.id:
                raise HttpError(403, "Accès refusé")
    cmd = getattr(f, "commande_pharmacie", None)
    soldee = f.est_soldee()
    return {
        "id": f.id,
        "numero_facture": f.numero_facture,
        "patient": f"{f.patient.nom} {f.patient.prenom}",
        "patient_id": f.patient.id,
        "montant_total": float(f.montant_total),
        "montant_apres_reduction": float(f.montant_apres_reduction),
        "reduction_appliquee": float(f.reduction_appliquee),
        "montant_restant": float(f.montant_restant()),
        "est_soldee": soldee,
        "telechargement_autorise": soldee,
        "statut": f.statut,
        "date_creation": f.date_creation,
        "date_echeance": f.date_echeance,
        "notes": f.notes or "",
        "commande_pharmacie_id": cmd.id if cmd else None,
        "lignes": [
            {
                "description": l.description,
                "quantite": l.quantite,
                "prix_unitaire": float(l.prix_unitaire),
                "total": float(l.total),
            }
            for l in f.lignes.all()  # noqa: E741
        ],
        "paiements": [
            {
                "montant": float(p.montant),
                "mode_paiement": p.mode_paiement,
                "date_paiement": p.date_paiement.isoformat(),
            }
            for p in f.paiements.all()
        ],
    }


@router.post("/factures")
@transaction.atomic
def create_facture(request, payload: FactureSchema):
    from sghi.api_auth import require_roles

    user, status, body = require_roles(request, "ADMIN", "SUPER_ADMIN", "SECRETAIRE")
    if status:
        return body
    from decimal import Decimal

    patient = get_object_or_404(Patient, id=payload.patient_id)
    hospitalisation = None
    if payload.hospitalisation_id:
        hospitalisation = get_object_or_404(
            Hospitalisation, id=payload.hospitalisation_id
        )

    montant_total = Decimal("0")
    reduction = Decimal("0")
    affiliation = (
        PatientAssurance.objects.filter(patient=patient, est_active=True)
        .select_related("assurance")
        .first()
    )
    if affiliation:
        taux = affiliation.assurance.taux_reduction  # noqa: F841
        # réduction calculée après ajout des lignes ; taux stocké pour recalcul
        reduction = Decimal("0")

    montant_apres_reduction = montant_total - reduction

    facture = Facture.objects.create(
        patient=patient,
        hospitalisation=hospitalisation,
        date_echeance=payload.date_echeance,
        montant_total=montant_total,
        montant_apres_reduction=montant_apres_reduction,
        reduction_appliquee=reduction,
        notes=payload.notes,
        statut="EN_ATTENTE",
    )

    return {"id": facture.id, "numero_facture": facture.numero_facture, "success": True}


def _recalculate_facture_totals(facture):
    from decimal import Decimal

    total = facture.lignes.aggregate(total=Sum("total"))["total"] or Decimal("0")
    affiliation = (
        PatientAssurance.objects.filter(patient=facture.patient, est_active=True)
        .select_related("assurance")
        .first()
    )
    reduction = Decimal("0")
    if affiliation and total:
        taux = affiliation.assurance.taux_reduction
        reduction = (total * taux / Decimal("100")).quantize(Decimal("0.01"))
    facture.montant_total = total
    facture.reduction_appliquee = reduction
    facture.montant_apres_reduction = total - reduction
    facture.save(
        update_fields=[
            "montant_total",
            "reduction_appliquee",
            "montant_apres_reduction",
        ]
    )


@router.post("/factures/lignes")
@transaction.atomic
def add_ligne_facture(request, payload: LigneFactureSchema):
    from sghi.api_guards import guard_billing

    _, st, body = guard_billing(request)
    if st:
        return st, body
    facture = get_object_or_404(Facture, id=payload.facture_id)
    if payload.type_ligne == 'EXAMEN_LABO':
        from billing.services import verifier_eligibilite_examen

        ok, msg = verifier_eligibilite_examen(facture.patient_id)
        if not ok:
            raise HttpError(403, msg)
    ligne = LigneFacture.objects.create(
        facture=facture,
        type_ligne=payload.type_ligne,
        description=payload.description,
        quantite=payload.quantite,
        prix_unitaire=payload.prix_unitaire,
    )

    _recalculate_facture_totals(facture)

    return {"id": ligne.id, "success": True}


# ========== ENDPOINTS PAIEMENTS ==========
@router.get("/paiements/recents")
def get_paiements_recents(request, limit: int = 10):
    """Derniers paiements toutes factures confondues, pour le tableau de bord
    comptable (ComptableHub.vue). Distinct de /factures/{id}/paiements qui
    nécessite un ID de facture précis."""
    from sghi.api_auth import require_roles

    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN", "COMPTABLE")
    if st:
        return st, body
    limit = min(max(1, limit), 50)
    paiements = Paiement.objects.select_related("facture__patient").order_by("-date_paiement")[:limit]
    return [
        {
            "id": p.id,
            "facture_id": p.facture_id,
            "numero_facture": p.facture.numero_facture,
            "patient": f"{p.facture.patient.nom} {p.facture.patient.prenom}",
            "montant": float(p.montant),
            "mode_paiement": p.mode_paiement,
            "date_paiement": p.date_paiement,
            "est_valide": p.est_valide,
        }
        for p in paiements
    ]


@router.get("/factures/{facture_id}/paiements", response=List[PaiementOut])
def get_paiements(request, facture_id: int):
    from sghi.api_auth import require_auth, get_user_role, get_patient_profile

    user, st, body = require_auth(request)
    if st:
        return st, body
    facture = get_object_or_404(Facture, id=facture_id)
    role = get_user_role(user)
    if role == "PATIENT":
        profile = get_patient_profile(user)
        if not profile or facture.patient_id != profile.id:
            raise HttpError(403, "Accès refusé")
    return list(facture.paiements.values())


@router.get("/factures/{facture_id}/public", auth=None)
def public_facture_page(request, facture_id: int, numero: str):
    """Page HTML publique — accessible via QR code sur la facture PDF."""
    from django.http import HttpResponse
    from django.template.loader import render_to_string
    from clinical.models import ParametresSite
    from clinical.rdv_notifications import branding_context

    f = get_object_or_404(
        Facture.objects.select_related("patient").prefetch_related(
            "lignes",
            "paiements",
            "commande_pharmacie",
        ),
        id=facture_id,
    )
    if f.numero_facture != (numero or "").strip():
        return HttpResponse(
            '<html><body style="font-family:sans-serif;padding:40px;text-align:center">'
            "<h2>Facture introuvable</h2><p>Le lien est invalide ou expiré.</p></body></html>",
            status=404,
        )
    site = ParametresSite.get_instance()
    cmd = getattr(f, "commande_pharmacie", None)
    html = render_to_string(
        "public/facture_verify.html",
        {
            "facture": f,
            "site": site,
            "logo_src": branding_context().get("logo_src"),
            "commande_id": cmd.id if cmd else None,
            "montant_restant": f.montant_restant(),
        },
    )
    return HttpResponse(html, content_type="text/html; charset=utf-8")


@router.get("/factures/{facture_id}/pdf")
def download_facture_pdf(request, facture_id: int, numero: Optional[str] = None):
    from sghi.api_auth import get_request_user, get_user_role

    f = get_object_or_404(Facture, id=facture_id)
    user = get_request_user(request)
    allowed = False
    if not f.est_soldee():
        raise HttpError(403, "Paiement requis avant téléchargement du reçu")
    if user:
        role = get_user_role(user)
        if role == "PATIENT":
            profile = getattr(user, "patient_profile", None)
            allowed = profile and f.patient_id == profile.id
        else:
            allowed = True
    elif numero and f.numero_facture == numero.strip():
        allowed = True
    if not allowed:
        raise HttpError(403, "Accès refusé")
    try:
        from billing.views import get_facture_pdf

        return get_facture_pdf(request, facture_id)
    except Exception as exc:
        import logging

        logging.getLogger(__name__).exception("PDF facture #%s", facture_id)
        return 500, {"success": False, "error": f"Échec génération PDF: {exc}"}


@router.post("/factures/{facture_id}/paiement")
def add_paiement_by_facture(request, facture_id: int, payload: PaiementFactureIn):
    """Alias compatible frontend/mobile."""
    schema = PaiementSchema(
        facture_id=facture_id,
        montant=payload.montant,
        mode_paiement=payload.mode_paiement,
        reference=payload.reference,
        code_confirmation=payload.code_confirmation,
        payment_details=payload.payment_details,
    )
    return add_paiement(request, schema)


@router.post("/paiements/mtn-test")
@transaction.atomic
def add_paiement_mtn_test(request, payload: PaiementSchema):
    """API de test MTN Mobile Money - Paiement à 0F pour tests uniquement"""
    from sghi.api_guards import guard_billing
    from django.conf import settings

    _, st, body = guard_billing(request)
    if st:
        return st, body

    # Vérifier si le mode test est activé
    if not getattr(settings, "ENABLE_MTN_TEST_MODE", False):
        return {"success": False, "error": "Mode test MTN désactivé"}

    facture = get_object_or_404(Facture, id=payload.facture_id)

    if facture.est_soldee():
        return {"success": False, "error": "Facture déjà soldée"}

    # Forcer le montant à 0F pour les tests
    montant_test = Decimal("0")

    paiement = Paiement.objects.create(
        facture=facture,
        montant=montant_test,
        mode_paiement="MTN_MOBILE_MONEY_TEST",
        reference=f"TEST_{payload.reference}",
        est_valide=True,  # Auto-validé en mode test
    )

    return {
        "success": True,
        "paiement_id": paiement.id,
        "reste_a_payer": facture.montant_restant(),
        "est_soldee": facture.est_soldee(),
        "mode_test": True,
        "montant_test": 0,
    }


@router.post("/paiements")
@transaction.atomic
def add_paiement(request, payload: PaiementSchema):
    from sghi.api_auth import require_auth, get_user_role, get_patient_profile
    from billing.payment_simulation import simulate_payment, normalize_mode

    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user)

    facture = get_object_or_404(Facture, id=payload.facture_id)
    patient_id = None
    if role == 'PATIENT':
        profile = get_patient_profile(user)
        if not profile or facture.patient_id != profile.id:
            raise HttpError(403, "Accès refusé à cette facture")
        patient_id = profile.id

    extra = payload.dict() if hasattr(payload, 'dict') else {}
    code_confirmation = payload.code_confirmation or extra.get('code_confirmation')
    payment_details = payload.payment_details or extra.get('payment_details') or {}

    try:
        return simulate_payment(
            facture=facture,
            montant=payload.montant,
            mode_raw=payload.mode_paiement,
            reference=payload.reference,
            user=user,
            role=role,
            patient_id=patient_id or facture.patient_id,
            code_confirmation=code_confirmation,
            payment_details=payment_details,
            skip_eligibility=(role in ('COMPTABLE', 'ADMIN', 'SUPER_ADMIN')),
        )
    except ValueError as exc:
        return 400, {'success': False, 'error': str(exc)}


@router.get("/paiements/export")
def export_paiements(
    request,
    facture_id: Optional[int] = None,
    mode_paiement: Optional[str] = None,
):
    from sghi.api_auth import require_auth, get_user_role

    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user)

    paiements = Paiement.objects.select_related("facture__patient")

    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        if not profile:
            raise HttpError(403, "Accès refusé")
        paiements = paiements.filter(facture__patient_id=profile.id)
    elif facture_id:
        paiements = paiements.filter(facture_id=facture_id)

    if mode_paiement:
        paiements = paiements.filter(mode_paiement=mode_paiement)

    from sghi.utils.exporters import BillingExporter
    return BillingExporter.export_paiements(paiements.order_by("-date_paiement"))


@router.get("/journal")
def get_journal_comptable(request, limit: int = 100):
    from sghi.api_auth import require_roles
    from .models import JournalComptable

    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN", "SECRETAIRE")
    if st:
        return body
    return list(
        JournalComptable.objects.all()[:limit].values(
            "reference",
            "date_ecriture",
            "type_ecriture",
            "compte",
            "libelle",
            "montant",
            "hash_integrite",
        )
    )


@router.post("/factures/auto-hospitalisation/{hospitalisation_id}")
def auto_facturer_hospitalisation(request, hospitalisation_id: int):
    from sghi.api_auth import require_staff, get_request_user
    from clinical.services import facturer_hospitalisation

    _, st, body = require_staff(request)
    if st:
        return st, body
    return facturer_hospitalisation(hospitalisation_id, user=get_request_user(request))
