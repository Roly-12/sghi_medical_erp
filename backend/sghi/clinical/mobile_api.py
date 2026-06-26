"""API mobile patient — push, messagerie, rappels, consentement."""

from typing import List, Optional

from django.shortcuts import get_object_or_404
from django.db import transaction
from django.utils import timezone
from ninja import Router, Schema

from clinical.models import (
    Patient,
    Medecin,
    PushDeviceToken,
    ConversationMedicale,
    MessageMedical,
    RappelMedicament,
    ConsentementPatient,
    RendezVous,
    ConstanteVitale,
    PlanSoin,
    SuiviPostOperatoire,
    Hospitalisation,
)
from clinical.utils.email import send_template_email
from sghi.api_auth import get_request_user, get_user_role, require_auth

router = Router(tags=["Mobile Patient"])


def _expediteur_label(user) -> str:
    if getattr(user, "patient_profile", None):
        return "patient"
    return "medecin"


def _user_can_access_conversation(user, conv: ConversationMedicale) -> bool:
    role = get_user_role(user)
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        return profile is not None and conv.patient_id == profile.id
    if role == "MEDECIN":
        return conv.medecin_id and conv.medecin.user_id == user.id
    return role in ("ADMIN", "SUPER_ADMIN", "SECRETAIRE")


def _serialize_conversation(c: ConversationMedicale) -> dict:
    last = c.messages.order_by("-created_at").first()
    med = c.medecin
    med_label = ""
    if med and med.user:
        med_label = f"Dr {med.user.last_name} {med.user.first_name}".strip()
    return {
        "id": c.id,
        "sujet": c.sujet,
        "patient": f"{c.patient.nom} {c.patient.prenom}".strip(),
        "patient_id": c.patient_id,
        "medecin": med_label,
        "medecin_id": c.medecin_id,
        "dernier_message": (last.contenu[:120] if last else ""),
    }


class PushTokenIn(Schema):
    token: str
    platform: str = "android"


class MessageIn(Schema):
    conversation_id: int
    contenu: str


class ConsentementIn(Schema):
    type_consentement: str
    accepte: bool


@router.post("/push/register")
def register_push_token(request, payload: PushTokenIn):
    user, st, body = require_auth(request)
    if st:
        return st, body
    PushDeviceToken.objects.update_or_create(
        token=payload.token,
        defaults={"user": user, "platform": payload.platform, "actif": True},
    )
    return {"success": True}


@router.get("/push/pending")
def pending_push_notifications(request):
    """File d'attente push (mobile interroge périodiquement)."""
    user, st, body = require_auth(request)
    if st:
        return st, body
    notifs = []
    role = get_user_role(user)
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        if profile:
            rdvs = RendezVous.objects.filter(
                patient=profile,
                statut="CONFIRME",
                date_heure__gte=timezone.now(),
                date_heure__lte=timezone.now() + timezone.timedelta(days=2),
            )
            for r in rdvs:
                notifs.append(
                    {
                        "type": "rdv_rappel",
                        "title": "Rendez-vous à venir",
                        "body": f"RDV Dr {r.medecin.user.last_name} le {r.date_heure:%d/%m à %H:%M}",
                    }
                )
            for rm in RappelMedicament.objects.filter(patient=profile, actif=True):
                notifs.append(
                    {
                        "type": "medicament",
                        "title": "Rappel médicament",
                        "body": f"{rm.libelle} — {rm.heure_rappel:%H:%M}",
                    }
                )
    return notifs


@router.post("/conversations")
@transaction.atomic
def creer_conversation(request, medecin_id: int, sujet: str = "Question médicale"):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return {"success": False, "error": "Profil patient requis"}
    conv = ConversationMedicale.objects.create(
        patient=profile,
        medecin_id=medecin_id,
        sujet=sujet,
    )
    return {"id": conv.id, "success": True}


@router.get("/conversations")
def list_conversations(request):
    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user)
    if role == "PATIENT":
        profile = getattr(user, "patient_profile", None)
        qs = ConversationMedicale.objects.filter(patient=profile, est_active=True)
    elif role == "MEDECIN":
        qs = ConversationMedicale.objects.filter(medecin__user=user, est_active=True)
    else:
        qs = ConversationMedicale.objects.filter(est_active=True)[:50]
    qs = qs.select_related("patient", "medecin__user").prefetch_related("messages")
    return [_serialize_conversation(c) for c in qs]


@router.post("/conversations/message")
@transaction.atomic
def envoyer_message(request, payload: MessageIn):
    user, st, body = require_auth(request)
    if st:
        return st, body
    conv = get_object_or_404(ConversationMedicale, id=payload.conversation_id)
    if not _user_can_access_conversation(user, conv):
        return 403, {"success": False, "error": "Accès refusé à cette conversation"}
    msg = MessageMedical.objects.create(
        conversation=conv, auteur=user, contenu=payload.contenu
    )
    return {"id": msg.id, "success": True}


@router.get("/conversations/{conversation_id}/messages")
def list_messages(request, conversation_id: int):
    user, st, body = require_auth(request)
    if st:
        return st, body
    conv = get_object_or_404(ConversationMedicale, id=conversation_id)
    if not _user_can_access_conversation(user, conv):
        return 403, {"success": False, "error": "Accès refusé"}
    msgs = MessageMedical.objects.filter(
        conversation_id=conversation_id
    ).select_related("auteur")
    return [
        {
            "id": m.id,
            "auteur": m.auteur.username,
            "expediteur": _expediteur_label(m.auteur),
            "contenu": m.contenu,
            "date": m.created_at.isoformat(),
            "lu": m.lu,
        }
        for m in msgs
    ]


@router.post("/consentements")
def enregistrer_consentement(request, payload: ConsentementIn):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return {"success": False, "error": "Patient requis"}
    ConsentementPatient.objects.create(
        patient=profile,
        type_consentement=payload.type_consentement,
        accepte=payload.accepte,
        ip_address=request.META.get("REMOTE_ADDR", ""),
    )
    return {"success": True}


@router.post("/rappels-medicaments")
def creer_rappel(request, libelle: str, heure_rappel: str):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return {"success": False, "error": "Patient requis"}
    from datetime import datetime

    h = datetime.strptime(heure_rappel, "%H:%M").time()
    RappelMedicament.objects.create(patient=profile, libelle=libelle, heure_rappel=h)
    return {"success": True}


class SuiviPostOpIn(Schema):
    jour_post_op: int = 1
    douleur: int = 0
    temperature: Optional[float] = None
    symptomes: str = ""
    notes: str = ""
    alerte_medecin: bool = False
    hospitalisation_id: Optional[int] = None


@router.get("/mes/constantes/tendances")
def mes_constantes_tendances(request):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    qs = ConstanteVitale.objects.filter(patient=profile).order_by("date_mesure")[:30]
    return {
        "labels": [c.date_mesure.strftime("%d/%m %H:%M") for c in qs],
        "fc": [c.frequence_cardiaque for c in qs],
        "ta_sys": [c.tension_systolique for c in qs],
        "temp": [float(c.temperature) if c.temperature else None for c in qs],
        "spo2": [c.spo2 for c in qs],
    }


@router.get("/mes/plans-soin")
def mes_plans_soin(request):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    qs = PlanSoin.objects.filter(patient=profile, statut="ACTIF")
    return [
        {
            "id": p.id,
            "libelle": p.libelle,
            "frequence_heures": p.frequence_heures,
            "prochaine_dose": p.prochaine_dose.isoformat()
            if p.prochaine_dose
            else None,
        }
        for p in qs
    ]


@router.get("/mes/rappels-medicaments")
def mes_rappels_medicaments(request):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    return [
        {
            "id": r.id,
            "libelle": r.libelle,
            "heure_rappel": r.heure_rappel.strftime("%H:%M"),
            "actif": r.actif,
        }
        for r in RappelMedicament.objects.filter(patient=profile, actif=True)
    ]


@router.get("/mes/suivi-post-op")
def mes_suivi_post_op(request):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    qs = SuiviPostOperatoire.objects.filter(patient=profile)[:30]
    return [
        {
            "id": s.id,
            "jour_post_op": s.jour_post_op,
            "douleur": s.douleur,
            "temperature": float(s.temperature) if s.temperature else None,
            "symptomes": s.symptomes,
            "notes": s.notes,
            "alerte_medecin": s.alerte_medecin,
            "date": s.created_at.isoformat(),
        }
        for s in qs
    ]


@router.post("/mes/suivi-post-op")
def creer_suivi_post_op(request, payload: SuiviPostOpIn):
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    s = SuiviPostOperatoire.objects.create(
        patient=profile,
        hospitalisation_id=payload.hospitalisation_id,
        jour_post_op=payload.jour_post_op,
        douleur=min(10, max(0, payload.douleur)),
        temperature=payload.temperature,
        symptomes=payload.symptomes,
        notes=payload.notes,
        alerte_medecin=payload.alerte_medecin,
    )
    if payload.alerte_medecin and profile.email:
        from sghi.security import envoyer_notification_patient

        envoyer_notification_patient(
            profile.email,
            "Alerte suivi post-opératoire",
            f"Jour {payload.jour_post_op} — douleur {payload.douleur}/10. {payload.symptomes}",
        )
    return {"id": s.id, "success": True}


@router.get("/mes/hospitalisation-recente")
def hospitalisation_recente_post_op(request):
    """Dernière hospitalisation terminée (base suivi post-op)."""
    user, st, body = require_auth(request)
    if st:
        return st, body
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return 403, {"success": False, "error": "Patient requis"}
    h = (
        Hospitalisation.objects.filter(
            patient=profile,
            statut="SORTIE",
        )
        .order_by("-date_sortie")
        .first()
    )
    if not h:
        return {"hospitalisation": None}
    return {
        "hospitalisation": {
            "id": h.id,
            "motif": h.motif,
            "date_entree": h.date_entree.isoformat(),
            "date_sortie": h.date_sortie.isoformat() if h.date_sortie else None,
        },
    }


def notifier_rdv_confirme(rdv):
    from clinical.rdv_notifications import notifier_rdv

    notifier_rdv(rdv, "demande")
