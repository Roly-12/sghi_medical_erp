import csv
import io
import logging

from ninja import NinjaAPI, Schema, Status
from ninja.errors import HttpError
from pydantic import validator
from .medecins_schemas import MedecinUpdateSchema
from datetime import datetime, timedelta  # noqa: F401
from typing import List, Optional
from uuid import uuid4
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction
from django.contrib.auth import (
    authenticate,
    login as django_login,
    logout as django_logout,
)
from django.middleware.csrf import get_token

from clinical.models import (
    Patient,
    Medecin,
    Batiment,
    Service,
    Chambre,
    Lit,
    Hospitalisation,
    ParametresSite,
    PhotoProfil,
)
from clinical.patient_settings_api import router as patient_settings_router
from sghi.ninja_auth import GlobalAPIAuth
from sghi.media_urls import absolute_media_url
from sghi.utils.exporters import (
    HospitalisationExporter,
    PharmacyExporter,
    LaboratoryExporter,
    BillingExporter,
)

logger = logging.getLogger(__name__)

api = NinjaAPI(
    title="SGHI Medical ERP API",
    version="1.0.0",
    description="API versionnée — préfixe canonique /api/v1/",
    auth=GlobalAPIAuth(),
)


# ========== SCHÉMAS ==========
class PatientSchema(Schema):
    nom: str
    prenom: str
    telephone: str
    email: Optional[str] = None
    
    @validator('telephone')
    def validate_telephone(cls, value):
        if not value or len(value) < 8:
            raise ValueError('Numéro de téléphone invalide')
        return value
    
    @validator('email')
    def validate_email(cls, value):
        if value and '@' not in value:
            raise ValueError('Email invalide')
        return value


class PatientOut(Schema):
    id: int
    nom: str
    prenom: str
    telephone: str
    email: Optional[str] = None
    version: int


class BatimentSchema(Schema):
    nom: str
    adresse: str = ""


class BatimentOut(Schema):
    id: int
    nom: str
    adresse: str


class ServiceSchema(Schema):
    nom: str
    batiment_id: int


class ServiceOut(Schema):
    id: int
    nom: str
    batiment: str


class ChambreSchema(Schema):
    numero: str
    service_id: int
    capacite: int = 1


class ChambreOut(Schema):
    id: int
    numero: str
    service: str
    capacite: int
    lits_count: int


class LitSchema(Schema):
    numero: str
    chambre_id: int


class LitOut(Schema):
    id: int
    numero: str
    chambre: str
    service: str
    occupe: bool


class HospitalisationSchema(Schema):
    patient_id: int
    lit_id: int
    medecin_id: int
    motif: str
    date_sortie_prevue: Optional[str] = None


class HospitalisationOut(Schema):
    id: int
    patient: str
    patient_id: int
    lit: str
    lit_id: int
    medecin: str
    date_entree: datetime
    motif: str
    statut: str


class MedecinSchema(Schema):
    user_id: int
    specialite: str
    telephone: str
    email: str


class MedecinOut(Schema):
    id: int
    nom: str
    prenom: str
    specialite: str
    telephone: str
    email: str
    # ✅ Champs ajoutés : sans eux, Django Ninja les retire silencieusement
    # de la réponse JSON à cause du `response=List[MedecinOut]` déclaré sur
    # l'endpoint /medecins, même si le code de la vue les renvoie bien.
    # C'est la cause racine de l'absence de photo et du statut Actif/Inactif
    # mal lu côté Vue.
    photo_url: Optional[str] = None
    est_visible_portail: bool = True
    est_actif: bool = True
    numero_ordre: Optional[str] = None


# ========== PHARMACY SCHEMAS ==========
class FournisseurSchema(Schema):
    nom: str
    code: str
    contact_personne: str
    telephone: str
    email: str
    adresse: str


class ProduitSchema(Schema):
    code: str
    nom: str
    categorie: str
    unite: str
    quantite_stock: int
    seuil_alerte: int
    prix_achat: float
    prix_vente: float
    lot: str
    date_fabrication: str
    date_peremption: str
    fournisseur_id: Optional[int] = None
    necessite_ordonnance: bool = True


class ProduitOut(Schema):
    id: int
    code: str
    nom: str
    categorie: str
    quantite_stock: int
    seuil_alerte: int
    est_critique: bool
    est_perime: bool
    prix_vente: float


class MouvementSchema(Schema):
    produit_id: int
    type_mouvement: str
    quantite: int
    motif: str
    reference: str = ""


# ========== PARAMETERS SCHEMAS ==========
class ParametresSiteSchema(Schema):
    nom_site: str
    email_contact: str
    telephone_contact: str
    adresse_siege: str
    footer_texte: str
    couleur_primaire: Optional[str] = None


class ParametresSiteOut(Schema):
    nom_site: str
    logo_url: Optional[str] = None
    email_contact: str
    telephone_contact: str
    adresse_siege: str
    footer_texte: str
    couleur_primaire: str


class LoginSchema(Schema):
    username: str
    password: str
    staff: bool = False  # True = portail personnel (MFA obligatoire si email)


class MFASendSchema(Schema):
    email: str


class MFAVerifySchema(Schema):
    email: str
    code: str


class RefreshTokenIn(Schema):
    refresh_token: str


class SyncPushIn(Schema):
    action: Optional[str] = None
    token: Optional[str] = None
    platform: Optional[str] = "android"
    entity: Optional[str] = None
    data: Optional[dict] = None


# ========== AUTHENTIFICATION ENDPOINTS ==========


def _user_role(user):
    from clinical.models import Role

    try:
        return user.role.role
    except Role.DoesNotExist:
        if getattr(user, "patient_profile", None):
            return "PATIENT"
        return None


def _user_payload(user):
    role = _user_role(user)
    payload = {
        "id": user.id,
        "username": user.username,
        "email": user.email,
        "role": role,
        "is_staff": user.is_staff,
    }
    profile = getattr(user, "patient_profile", None)
    if profile:
        payload["patient_id"] = profile.id
        payload["prenom"] = profile.prenom
        payload["nom"] = profile.nom
        payload["display_name"] = profile.prenom or f"Patient #{profile.id:05d}"
        payload["identifiant"] = f"SGHI-{str(profile.uuid).split('-')[0].upper()}"
    elif user.first_name:
        payload["display_name"] = user.first_name
    elif user.username and "@" not in user.username:
        payload["display_name"] = user.username
    return payload


def _complete_login_response(request, user):
    from sghi.security import enregistrer_session, active_sessions, supprimer_session
    from sghi.jwt_auth import create_access_token, create_refresh_token

    if user.id in active_sessions:
        supprimer_session(user.id)
    django_login(request, user)
    enregistrer_session(user.id, request.session.session_key)
    role = _user_role(user)
    out = {
        "success": True,
        "mfa_required": False,
        "user": _user_payload(user),
        "access_token": create_access_token(user.id, role),
        "refresh_token": create_refresh_token(user.id),
        "message": "Connexion réussie",
    }
    meta = getattr(user, "login_meta", None)
    if meta and meta.show_credentials_popup:
        out["credentials_popup"] = {
            "title": "Vos identifiants de connexion",
            "username": user.username,
            "password": meta.password_visible or "",
            "message": meta.popup_message
            or (
                f"Identifiant : {user.username}\nMot de passe : {meta.password_visible}"
            ),
        }
    return out


@api.post(
    "/login",
    response={200: dict, 401: dict, 403: dict, 400: dict, 500: dict},
    auth=None,
)
def login_view(request, payload: LoginSchema):
    from sghi.security import generer_code_mfa, envoyer_code_mfa
    from sghi.brute_force_protection import (
        check_login_lockout,
        record_login_failure,
        clear_login_attempts,
        lockout_message,
    )

    username = payload.username.strip()
    locked, retry = check_login_lockout(username)
    if locked:
        raise HttpError(429, lockout_message(retry, "ce compte"))

    user = authenticate(
        request, username=username, password=payload.password
    )
    if not user:
        locked, retry = record_login_failure(username)
        if locked:
            raise HttpError(429, lockout_message(retry, "ce compte"))
        return 401, {"success": False, "error": "Identifiants invalides"}

    clear_login_attempts(username)

    role = _user_role(user)

    if payload.staff:
        if role == "PATIENT":
            return 403, {
                "success": False,
                "error": "Compte patient — utilisez la connexion patient (avec code MFA si demandé)",
            }
        email = user.email
        if not email:
            return _complete_login_response(request, user)
        from sghi.mfa_store import normalize_email, store_pending_login

        code = generer_code_mfa()
        email_norm = normalize_email(email)
        store_pending_login(email_norm, user.id, code)
        if not envoyer_code_mfa(email, code):
            return 500, {
                "success": False,
                "error": (
                    "Impossible d'envoyer le code MFA. "
                    "Sur Render Free : ajoutez BREVO_API_KEY et BREVO_SENDER_EMAIL (expéditeur vérifié sur brevo.com)."
                ),
            }
        return {
            "success": True,
            "mfa_required": True,
            "email": email_norm,
            "message": "Code MFA envoyé par email",
        }

    if role != "PATIENT":
        return 403, {
            "success": False,
            "error": "Compte personnel — utilisez « Connexion staff » en bas de la page",
        }

    email = user.email
    if not email:
        return _complete_login_response(request, user)

    from sghi.mfa_store import normalize_email, store_pending_login

    code = generer_code_mfa()
    email_norm = normalize_email(email)
    store_pending_login(email_norm, user.id, code)
    if not envoyer_code_mfa(email, code):
        return 500, {
            "success": False,
            "error": (
                "Impossible d'envoyer le code MFA. "
                "Sur Render Free : ajoutez BREVO_API_KEY et BREVO_SENDER_EMAIL (expéditeur vérifié sur brevo.com)."
            ),
        }

    return {
        "success": True,
        "mfa_required": True,
        "email": email_norm,
        "message": "Code MFA envoyé par email",
    }


@api.post("/refresh-token", auth=None)
def refresh_token_view(request, payload: RefreshTokenIn):
    from sghi.jwt_auth import rotate_refresh_token
    from sghi.brute_force_protection import (
        get_client_ip,
        record_refresh_failure,
        clear_refresh_attempts,
        lockout_message,
        is_identity_locked,
    )

    ip = get_client_ip(request)
    locked, retry = is_identity_locked("refresh", ip)
    if locked:
        raise HttpError(429, lockout_message(retry, "le renouvellement de session"))

    token = payload.refresh_token
    if not token:
        return {"success": False, "error": "refresh_token requis"}
    rotated = rotate_refresh_token(token)
    if not rotated:
        locked, retry = record_refresh_failure(ip)
        if locked:
            raise HttpError(429, lockout_message(retry, "le renouvellement de session"))
        return {"success": False, "error": "Token invalide ou expiré"}
    clear_refresh_attempts(ip)
    access, refresh = rotated
    return {"success": True, "access_token": access, "refresh_token": refresh}


@api.post("/logout")
def logout_view(request):
    from sghi.security import supprimer_session

    if request.user.is_authenticated:
        supprimer_session(request.user.id)
    django_logout(request)
    return {"success": True, "message": "Déconnexion réussie"}

@api.get("/csrf", auth=None)
def get_csrf_token(request):

    return {"csrfToken": get_token(request)}


# ========== ENDPOINTS PATIENTS ==========
def _health_payload():
    from django.db import connection

    db_ok = True
    try:
        connection.ensure_connection()
    except Exception:
        db_ok = False
    return {
        "status": "ok" if db_ok else "degraded",
        "database": "online" if db_ok else "offline",
        "timestamp": datetime.now().isoformat(),
        "version": "1.0.0",
    }


@api.get("/health", auth=None)
def health(request):
    return _health_payload()


@api.get("/sante", auth=None)
def sante(request):
    return _health_payload()


@api.get("/metrics", auth=None)
def prometheus_metrics(request):
    """Métriques Prometheus (CdC observabilité — Grafana)."""
    from clinical.models import Patient, Hospitalisation, AuditLog
    from sghi.metrics_middleware import get_metrics_snapshot

    snap = get_metrics_snapshot()
    avg = (
        (snap["duration_sum"] / snap["duration_count"]) if snap["duration_count"] else 0
    )
    lines = [
        "# HELP sghi_patients_total Nombre de patients",
        f"sghi_patients_total {Patient.objects.count()}",
        "# HELP sghi_hospitalisations_actives Hospitalisations actives",
        f"sghi_hospitalisations_actives {Hospitalisation.objects.filter(statut='ACTIVE').count()}",
        "# HELP sghi_audit_entries_total Entrées journal audit",
        f"sghi_audit_entries_total {AuditLog.objects.count()}",
        "# HELP sghi_http_requests_total Requêtes API depuis démarrage",
        f"sghi_http_requests_total {snap['requests_total']}",
        "# HELP sghi_http_errors_5xx_total Erreurs serveur 5xx",
        f"sghi_http_errors_5xx_total {snap['errors_5xx']}",
        "# HELP sghi_http_request_duration_seconds_avg Latence moyenne",
        f"sghi_http_request_duration_seconds_avg {avg:.6f}",
    ]
    from django.http import HttpResponse

    return HttpResponse(
        "\n".join(lines) + "\n", content_type="text/plain; version=0.0.4"
    )


@api.get("/patients")
def get_patients(request, page: int = 1, page_size: int = 25):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from sghi.pagination import paginate_queryset
    from clinical.role_sync import STAFF_ROLE_CODES

    qs = (
        Patient.objects.select_related('user', 'user__role')
        .exclude(user__role__role__in=STAFF_ROLE_CODES)
        .order_by("-created_at")
    )
    p = paginate_queryset(qs, page, page_size)
    p["items"] = [
        {
            "id": x.id,
            "nom": x.nom,
            "prenom": x.prenom,
            "telephone": x.telephone,
            "email": x.email or "",
            "version": x.version,
        }
        for x in p["items"]
    ]
    return p


@api.post("/patients")
def create_patient(request, payload: PatientSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    import io
    import base64
    import qrcode

    email = payload.email.strip().lower() if payload.email else None
    if email:
        from django.contrib.auth.models import User

        if Patient.objects.filter(email__iexact=email).exists():
            return {"success": False, "error": "Cet email est déjà utilisé"}
        if User.objects.filter(email__iexact=email).exists():
            return {"success": False, "error": "Cet email est déjà utilisé"}

    patient = Patient.objects.create(
        uuid=uuid4(),
        nom=payload.nom,
        prenom=payload.prenom,
        telephone=payload.telephone,
        email=email,
        version=1,
    )
    qr = qrcode.QRCode(version=1, box_size=8, border=2)
    qr.add_data(str(patient.uuid))
    qr.make(fit=True)
    buf = io.BytesIO()
    qr.make_image(fill_color="black", back_color="white").save(buf, format="PNG")
    qr_b64 = base64.b64encode(buf.getvalue()).decode()
    return {
        "id": patient.id,
        "uuid": str(patient.uuid),
        "qr_code_base64": qr_b64,
        "success": True,
        "message": "Patient créé avec succès",
    }


@api.get("/patients/by-uuid/{uuid_str}", response=PatientOut)
def get_patient_by_uuid(request, uuid_str: str):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    return get_object_or_404(Patient, uuid=uuid_str)


@api.get("/patients/{patient_id}", response=PatientOut)
def get_patient(request, patient_id: int):
    from sghi.api_auth import require_patient_self_or_staff

    _, status, body = require_patient_self_or_staff(request, patient_id)
    if status:
        return status, body
    return get_object_or_404(Patient, id=patient_id)


@api.put("/patients/{patient_id}")
def update_patient(
    request, patient_id: int, payload: PatientSchema, version: Optional[int] = None
):
    from sghi.api_auth import require_staff, audit_entity_change

    user, status, body = require_staff(request)
    if status:
        return status, body
    patient = get_object_or_404(Patient, id=patient_id)
    old = {
        "nom": patient.nom,
        "prenom": patient.prenom,
        "telephone": patient.telephone,
        "email": patient.email,
        "version": patient.version,
    }
    if version is not None and patient.version != version:
        return 409, {
            "success": False,
            "error": "Conflit de version — rechargement requis",
            "current_version": patient.version,
        }
    email = payload.email.strip().lower() if payload.email and payload.email.strip() else None
    if email:
        from django.contrib.auth.models import User

        if Patient.objects.filter(email__iexact=email).exclude(id=patient_id).exists():
            return 400, {"success": False, "error": "Cet email est déjà utilisé"}
        if (
            User.objects.filter(email__iexact=email)
            .exclude(id=patient.user_id)
            .exists()
        ):
            return 400, {"success": False, "error": "Cet email est déjà utilisé"}
    patient.nom = payload.nom
    patient.prenom = payload.prenom
    patient.telephone = payload.telephone
    patient.email = email
    patient.version += 1
    patient.save()
    audit_entity_change(
        user,
        "PATIENT_MODIFIE",
        "Patient",
        patient.id,
        old,
        {
            "nom": patient.nom,
            "prenom": patient.prenom,
            "telephone": patient.telephone,
            "email": patient.email,
            "version": patient.version,
        },
        request,
    )
    return {"success": True, "message": "Patient mis à jour"}


@api.delete("/patients/{patient_id}")
def delete_patient(request, patient_id: int):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    patient = get_object_or_404(Patient, id=patient_id)
    patient.delete()
    return {"success": True, "message": "Patient supprimé"}


# ========== ENDPOINTS MEDECINS ==========
@api.get("/medecins")
def get_medecins(request):
    from sghi.api_auth import require_auth
    from clinical.models import Medecin
    
    _, status, body = require_auth(request)
    if status:
        return status, body
    
    medecins = Medecin.objects.select_related('user').all().order_by('user__last_name', 'user__first_name')
    
    return [{
        "id": m.id,
        "nom": m.user.last_name,
        "prenom": m.user.first_name,
        "specialite": m.specialite,
        "telephone": m.telephone,
        "email": m.email,
        "photo_url": absolute_media_url(m.photo.url, request) if m.photo and m.photo.name else None,
        "est_visible_portail": m.est_visible_portail,
        "est_actif": m.est_actif,
        "numero_ordre": m.numero_ordre,
    } for m in medecins]


@api.post("/medecins")
def create_medecin(request, payload: MedecinSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from django.contrib.auth.models import User

    user = get_object_or_404(User, id=payload.user_id)
    medecin = Medecin.objects.create(
        user=user,
        specialite=payload.specialite,
        telephone=payload.telephone,
        email=payload.email,
        est_visible_portail=True,
    )
    return {"id": medecin.id, "success": True}

@api.put("/medecins/{medecin_id}")
def update_medecin(request, medecin_id: int, payload: MedecinUpdateSchema):
    from sghi.api_auth import require_staff
    from django.shortcuts import get_object_or_404
    from clinical.models import Medecin
    from django.contrib.auth.models import User
    
    _, status, body = require_staff(request)
    if status:
        return status, body
    
    medecin = get_object_or_404(Medecin, id=medecin_id)
    
    # Mettre à jour les champs si présents
    if payload.nom is not None:
        user = medecin.user
        user.last_name = payload.nom
        user.save()
    
    if payload.prenom is not None:
        user = medecin.user
        user.first_name = payload.prenom
        user.save()
    
    if payload.specialite is not None:
        medecin.specialite = payload.specialite
    
    if payload.telephone is not None:
        medecin.telephone = payload.telephone
    
    if payload.email is not None:
        medecin.email = payload.email
        user = medecin.user
        user.email = payload.email
        user.save()
    
    if payload.numero_ordre is not None:
        medecin.numero_ordre = payload.numero_ordre
    
    if payload.est_actif is not None:
        medecin.est_actif = payload.est_actif
    
    if payload.est_visible_portail is not None:
        medecin.est_visible_portail = payload.est_visible_portail
    
    medecin.save()
    
    return {"success": True, "message": "Médecin mis à jour avec succès"}

@api.delete("/medecins/{medecin_id}")
@transaction.atomic
def delete_medecin(request, medecin_id: int):
    from sghi.api_auth import require_staff
    _, status, body = require_staff(request)
    if status:
        return status, body
    medecin = get_object_or_404(Medecin, id=medecin_id)
    user = medecin.user
    medecin.delete()
    user.delete()
    return {"success": True, "message": "Médecin supprimé"}


class MedecinCompteSchema(Schema):
    email: str
    nom: str
    prenom: str
    specialite: str
    telephone: str
    password: str


@api.post("/medecins/compte")
@transaction.atomic
def create_medecin_compte(request, payload: MedecinCompteSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from django.contrib.auth.models import User
    from clinical.models import Role

    email = payload.email.strip().lower()
    if User.objects.filter(email__iexact=email).exists():
        return {"success": False, "error": "Email déjà utilisé"}
    user = User.objects.create_user(
        username=email,
        email=email,
        password=payload.password,
        first_name=payload.prenom,
        last_name=payload.nom,
    )
    Role.objects.create(user=user, role="MEDECIN")
    medecin = Medecin.objects.create(
        user=user,
        specialite=payload.specialite,
        telephone=payload.telephone,
        email=email,
        est_visible_portail=True,
    )
    return {"id": medecin.id, "success": True}


# ========== ENDPOINTS BATIMENTS ==========
@api.get("/batiments", response=List[BatimentOut])
def get_batiments(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    return Batiment.objects.all()


@api.post("/batiments")
def create_batiment(request, payload: BatimentSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    batiment = Batiment.objects.create(nom=payload.nom, adresse=payload.adresse)
    return {"id": batiment.id, "success": True}


# ========== ENDPOINTS SERVICES ==========
@api.get("/services", response=List[ServiceOut])
def get_services(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    services = Service.objects.select_related("batiment").all()
    return [{"id": s.id, "nom": s.nom, "batiment": s.batiment.nom} for s in services]


@api.post("/services")
def create_service(request, payload: ServiceSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    batiment = get_object_or_404(Batiment, id=payload.batiment_id)
    service = Service.objects.create(nom=payload.nom, batiment=batiment)
    return {"id": service.id, "success": True}


# ========== ENDPOINTS CHAMBRES ==========
@api.get("/chambres", response=List[ChambreOut])
def get_chambres(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    chambres = Chambre.objects.select_related("service").all()
    return [
        {
            "id": c.id,
            "numero": c.numero,
            "service": c.service.nom,
            "capacite": c.capacite,
            "lits_count": c.lits.count(),
        }
        for c in chambres
    ]


@api.post("/chambres")
def create_chambre(request, payload: ChambreSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    service = get_object_or_404(Service, id=payload.service_id)
    chambre = Chambre.objects.create(
        numero=payload.numero, service=service, capacite=payload.capacite
    )
    return {"id": chambre.id, "success": True}


# ========== ENDPOINTS LITS ==========
@api.get("/lits", response=List[LitOut])
def get_lits(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    lits = Lit.objects.select_related("chambre__service").all()
    return [
        {
            "id": lit.id,
            "numero": lit.numero,
            "chambre": lit.chambre.numero,
            "service": lit.chambre.service.nom,
            "occupe": lit.occupe,
        }
        for lit in lits
    ]


@api.get("/lits/disponibles", response=List[LitOut])
def get_lits_disponibles(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    lits = Lit.objects.filter(occupe=False, est_actif=True).select_related(
        "chambre__service"
    )
    return [
        {
            "id": lit.id,
            "numero": lit.numero,
            "chambre": lit.chambre.numero,
            "service": lit.chambre.service.nom,
            "occupe": lit.occupe,
        }
        for lit in lits
    ]


@api.post("/lits")
def create_lit(request, payload: LitSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    chambre = get_object_or_404(Chambre, id=payload.chambre_id)
    lit = Lit.objects.create(numero=payload.numero, chambre=chambre)
    return {"id": lit.id, "success": True}


@api.put("/lits/{lit_id}/occuper")
def occuper_lit(request, lit_id: int):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    lit = get_object_or_404(Lit, id=lit_id)
    lit.occupe = True
    lit.save()
    return {"success": True, "message": f"Lit {lit.numero} occupé"}


@api.put("/lits/{lit_id}/liberer")
def liberer_lit(request, lit_id: int):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    lit = get_object_or_404(Lit, id=lit_id)
    lit.occupe = False
    lit.save()
    return {"success": True, "message": f"Lit {lit.numero} libéré"}


# ========== ENDPOINTS HOSPITALISATIONS ==========
@api.get("/hospitalisations")
def get_hospitalisations(
    request, service_id: Optional[int] = None, statut: Optional[str] = None,
    page: int = 1, page_size: int = 25
):
    from sghi.api_auth import require_staff
    from sghi.pagination import paginate_queryset

    _, status, body = require_staff(request)
    if status:
        return status, body
    hospits = Hospitalisation.objects.select_related(
        "patient", "lit__chambre__service", "medecin_referent"
    ).order_by("-date_entree")
    if service_id:
        hospits = hospits.filter(lit__chambre__service_id=service_id)
    if statut:
        hospits = hospits.filter(statut=statut)

    p = paginate_queryset(hospits, page, page_size)
    p["items"] = [
        {
            "id": h.id,
            "patient": f"{h.patient.nom} {h.patient.prenom}",
            "patient_id": h.patient.id,
            "lit": f"Lit {h.lit.numero} - {h.lit.chambre.service.nom}",
            "lit_id": h.lit.id,
            "medecin": f"Dr {h.medecin_referent.user.last_name}",
            "date_entree": h.date_entree.isoformat(),
            "motif": h.motif,
            "statut": h.statut,
        }
        for h in p["items"]
    ]
    return p


@api.get("/hospitalisations/actives", response=List[HospitalisationOut])
def get_hospitalisations_actives(request, service_id: Optional[int] = None):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    hospits = Hospitalisation.objects.filter(statut="ACTIVE").select_related(
        "patient", "lit__chambre__service", "medecin_referent"
    )
    if service_id:
        hospits = hospits.filter(lit__chambre__service_id=service_id)
    return [
        {
            "id": h.id,
            "patient": f"{h.patient.nom} {h.patient.prenom}",
            "patient_id": h.patient.id,
            "lit": f"Lit {h.lit.numero}",
            "lit_id": h.lit.id,
            "medecin": f"Dr {h.medecin_referent.user.last_name}",
            "date_entree": h.date_entree,
            "motif": h.motif,
            "statut": h.statut,
        }
        for h in hospits
    ]


@api.get("/hospitalisations/export")
def export_hospitalisations(
    request,
    service_id: Optional[int] = None,
    statut: Optional[str] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV hospitalisations (paginé) — staff uniquement."""
    from sghi.api_auth import require_staff, get_request_user, get_user_role

    _, status, body = require_staff(request)
    if status:
        return status, body

    user = get_request_user(request)
    role = get_user_role(user)

    qs = Hospitalisation.objects.select_related(
        "patient", "lit__chambre__service", "medecin_referent"
    )
    if service_id:
        qs = qs.filter(lit__chambre__service_id=service_id)
    if statut:
        qs = qs.filter(statut=statut)

    # Segmenter minimal (médecin => seulement ses hospit)
    if role in ("MEDECIN",):
        qs = qs.filter(medecin_referent__user_id=user.id)

    qs = qs.order_by("-date_entree")

    from sghi.pagination import paginate_queryset

    page_data = paginate_queryset(qs, page=page, page_size=page_size)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Patient",
            "Service",
            "Chambre",
            "Lit",
            "Medecin",
            "Date entrée",
            "Date sortie prévue",
            "Date sortie",
            "Motif",
            "Statut",
        ]
    )

    for h in page_data["items"]:
        writer.writerow(
            [
                h.id,
                f"{h.patient.nom} {h.patient.prenom}",
                h.lit.chambre.service.nom
                if h.lit and h.lit.chambre and h.lit.chambre.service
                else "",
                h.lit.chambre.numero if h.lit and h.lit.chambre else "",
                h.lit.numero if h.lit else "",
                f"Dr {h.medecin_referent.user.last_name}" if h.medecin_referent else "",
                h.date_entree.isoformat() if h.date_entree else "",
                h.date_sortie_prevue.isoformat() if h.date_sortie_prevue else "",
                h.date_sortie.isoformat() if h.date_sortie else "",
                h.motif,
                h.statut,
            ]
        )

    filename = f"hospitalisations_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@api.post("/hospitalisations")
@transaction.atomic
def create_hospitalisation(request, payload: HospitalisationSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    patient = get_object_or_404(Patient, id=payload.patient_id)
    lit = get_object_or_404(Lit, id=payload.lit_id)
    medecin = get_object_or_404(Medecin, id=payload.medecin_id)

    if lit.occupe:
        return {"success": False, "error": f"Le lit {lit.numero} est déjà occupé"}

    dsp = None
    if payload.date_sortie_prevue:
        from datetime import date as date_cls

        dsp = date_cls.fromisoformat(str(payload.date_sortie_prevue)[:10])

    hospitalisation = Hospitalisation.objects.create(
        patient=patient,
        lit=lit,
        medecin_referent=medecin,
        motif=payload.motif,
        date_sortie_prevue=dsp,
    )

    return {
        "id": hospitalisation.id,
        "patient": f"{patient.nom} {patient.prenom}",
        "lit": f"Lit {lit.numero}",
        "medecin": f"Dr {medecin.user.last_name}",
        "date_entree": hospitalisation.date_entree,
        "motif": hospitalisation.motif,
        "statut": hospitalisation.statut,
        "success": True,
    }


@api.post("/hospitalisations/{hospitalisation_id}/sortie")
@transaction.atomic
def sortie_patient(request, hospitalisation_id: int):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    hospitalisation = get_object_or_404(Hospitalisation, id=hospitalisation_id)

    if hospitalisation.statut == "SORTIE":
        return {"success": False, "error": "Patient déjà sorti"}

    hospitalisation.lit.occupe = False
    hospitalisation.lit.save()
    hospitalisation.date_sortie = datetime.now()
    hospitalisation.statut = "SORTIE"
    hospitalisation.save()

    return {
        "success": True,
        "message": f"Patient {hospitalisation.patient.nom} {hospitalisation.patient.prenom} sorti avec succès",
        "date_sortie": hospitalisation.date_sortie,
    }


# ========== PHARMACY ENDPOINTS ==========
@api.get("/pharmacy/fournisseurs")
def get_fournisseurs(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import Fournisseur

    fournisseurs = Fournisseur.objects.filter(est_actif=True)
    return list(fournisseurs.values("id", "nom", "code", "telephone", "email"))


@api.post("/pharmacy/fournisseurs")
def create_fournisseur(request, payload: FournisseurSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import Fournisseur

    fournisseur = Fournisseur.objects.create(
        nom=payload.nom,
        code=payload.code,
        contact_personne=payload.contact_personne,
        telephone=payload.telephone,
        email=payload.email,
        adresse=payload.adresse,
    )
    return {"id": fournisseur.id, "success": True}


@api.delete("/pharmacy/fournisseurs/{fournisseur_id}")
def delete_fournisseur(request, fournisseur_id: int):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import Fournisseur

    fournisseur = get_object_or_404(Fournisseur, id=fournisseur_id)
    fournisseur.est_actif = False
    fournisseur.save()
    return {"success": True, "message": "Fournisseur désactivé"}


@api.get("/pharmacy/produits/export")
def export_produits_pharmacie(
    request,
    service_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    """Export CSV pharmacie (paginé) — staff uniquement; PATIENT exclu."""
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body

    from pharmacy.models import ProduitPharmaceutique

    qs = ProduitPharmaceutique.objects.filter(est_actif=True)

    # PATIENT n’a pas accès: require_staff l’exclut.

    from sghi.pagination import paginate_queryset

    qs = qs.order_by("nom")
    page_data = paginate_queryset(qs, page=page, page_size=page_size)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(
        [
            "ID",
            "Code",
            "Nom",
            "Catégorie",
            "Quantité stock",
            "Seuil alerte",
            "Lot",
            "Date fabrication",
            "Date peremption",
            "Fournisseur",
            "Critique",
            "Périmé",
            "Prix vente",
        ]
    )

    for p in page_data["items"]:
        writer.writerow(
            [
                p.id,
                p.code,
                p.nom,
                p.categorie,
                p.quantite_stock,
                p.seuil_alerte,
                p.lot,
                p.date_fabrication.isoformat() if p.date_fabrication else "",
                p.date_peremption.isoformat() if p.date_peremption else "",
                p.fournisseur.nom if p.fournisseur else "",
                "Oui" if p.est_critique() else "Non",
                "Oui" if p.est_perime() else "Non",
                float(p.prix_vente),
            ]
        )

    filename = f"pharmacy_produits_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response


@api.get("/pharmacy/produits")
def get_produits(request, page: int = 1, page_size: int = 25):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique
    from sghi.pagination import paginate_queryset

    produits = ProduitPharmaceutique.objects.filter(est_actif=True).order_by("nom")
    p = paginate_queryset(produits, page, page_size)
    p["items"] = [
        {
            "id": x.id,
            "code": x.code,
            "nom": x.nom,
            "categorie": x.categorie,
            "quantite_stock": x.quantite_stock,
            "seuil_alerte": x.seuil_alerte,
            "prix_achat": float(x.prix_achat),
            "prix_vente": float(x.prix_vente),
            "date_peremption": x.date_peremption.isoformat(),
            "lot": x.lot,
            "est_actif": x.est_actif,
            "necessite_ordonnance": x.necessite_ordonnance,
            "est_critique": x.est_critique(),
            "est_perime": x.est_perime(),
        }
        for x in p["items"]
    ]
    return p


@api.get("/pharmacy/produits/stats")
def get_produits_stats(request):
    """Statistiques globales d'inventaire calculées côté base de données,
    pour éviter de charger toute la table produits côté client."""
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique
    from django.db.models import F, Sum
    from datetime import date

    qs = ProduitPharmaceutique.objects.filter(est_actif=True)
    total = qs.count()
    critiques = qs.filter(quantite_stock__lte=F("seuil_alerte")).count()
    perimes = qs.filter(date_peremption__lt=date.today()).count()
    valeur = qs.aggregate(v=Sum(F("quantite_stock") * F("prix_vente")))["v"] or 0
    return {
        "total": total,
        "critiques": critiques,
        "perimes": perimes,
        "valeur": float(valeur),
    }


@api.get("/pharmacy/produits/critiques", response=List[ProduitOut])
def get_produits_critiques(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique

    produits = ProduitPharmaceutique.objects.filter(est_actif=True)
    critiques = [p for p in produits if p.est_critique()]
    return [
        {
            "id": p.id,
            "code": p.code,
            "nom": p.nom,
            "categorie": p.categorie,
            "quantite_stock": p.quantite_stock,
            "seuil_alerte": p.seuil_alerte,
            "est_critique": True,
            "est_perime": p.est_perime(),
            "prix_vente": float(p.prix_vente),
        }
        for p in critiques
    ]


@api.post("/pharmacy/produits")
def create_produit(request, payload: ProduitSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique, Fournisseur
    from datetime import datetime

    fournisseur = None
    if payload.fournisseur_id:
        fournisseur = get_object_or_404(Fournisseur, id=payload.fournisseur_id)

    produit = ProduitPharmaceutique.objects.create(
        code=payload.code,
        nom=payload.nom,
        categorie=payload.categorie,
        unite=payload.unite,
        quantite_stock=payload.quantite_stock,
        seuil_alerte=payload.seuil_alerte,
        prix_achat=payload.prix_achat,
        prix_vente=payload.prix_vente,
        lot=payload.lot,
        date_fabrication=datetime.strptime(payload.date_fabrication, "%Y-%m-%d").date(),
        date_peremption=datetime.strptime(payload.date_peremption, "%Y-%m-%d").date(),
        fournisseur=fournisseur,
        necessite_ordonnance=payload.necessite_ordonnance,
    )
    return {"id": produit.id, "success": True}


@api.put("/pharmacy/produits/{produit_id}")
def update_produit(request, produit_id: int, payload: ProduitSchema):
    """Met à jour un produit pharmaceutique existant. Cette route était appelée
    par le frontend (modifier un produit dans l'inventaire) mais n'existait pas
    encore — seul un POST de création existait."""
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique, Fournisseur
    from datetime import datetime

    produit = get_object_or_404(ProduitPharmaceutique, id=produit_id)

    fournisseur = None
    if payload.fournisseur_id:
        fournisseur = get_object_or_404(Fournisseur, id=payload.fournisseur_id)

    produit.code = payload.code
    produit.nom = payload.nom
    produit.categorie = payload.categorie
    produit.unite = payload.unite
    produit.quantite_stock = payload.quantite_stock
    produit.seuil_alerte = payload.seuil_alerte
    produit.prix_achat = payload.prix_achat
    produit.prix_vente = payload.prix_vente
    produit.lot = payload.lot
    produit.date_fabrication = datetime.strptime(payload.date_fabrication, "%Y-%m-%d").date()
    produit.date_peremption = datetime.strptime(payload.date_peremption, "%Y-%m-%d").date()
    produit.fournisseur = fournisseur
    produit.necessite_ordonnance = payload.necessite_ordonnance
    produit.save()

    return {"id": produit.id, "success": True}


@api.delete("/pharmacy/produits/{produit_id}")
def delete_produit(request, produit_id: int):
    """Supprime (désactive) un produit pharmaceutique. Route appelée par le
    frontend mais absente jusqu'ici — voir update_produit ci-dessus pour le
    même constat sur la modification."""
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique

    produit = get_object_or_404(ProduitPharmaceutique, id=produit_id)
    # Désactivation plutôt que suppression physique : un produit peut déjà être
    # référencé par des mouvements de stock ou des lignes de commande passées,
    # qu'on ne veut pas perdre/casser par une suppression en cascade.
    produit.est_actif = False
    produit.save(update_fields=["est_actif"])
    return {"success": True}


@api.post("/pharmacy/mouvement")
def add_mouvement(request, payload: MouvementSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import ProduitPharmaceutique, MouvementStock

    produit = get_object_or_404(ProduitPharmaceutique, id=payload.produit_id)

    if payload.type_mouvement == "SORTIE" and produit.quantite_stock < payload.quantite:
        return {
            "success": False,
            "error": f"Stock insuffisant. Disponible: {produit.quantite_stock}",
        }

    mouvement = MouvementStock.objects.create(
        produit=produit,
        type_mouvement=payload.type_mouvement,
        quantite=payload.quantite,
        motif=payload.motif,
        reference=payload.reference,
        utilisateur=request.user,
    )

    return {
        "success": True,
        "mouvement_id": mouvement.id,
        "nouveau_stock": produit.quantite_stock,
    }


@api.get("/pharmacy/mouvements")
def get_mouvements(request, produit_id: Optional[int] = None, limit: int = 50):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from pharmacy.models import MouvementStock

    mouvements = MouvementStock.objects.select_related("produit", "utilisateur").all()
    if produit_id:
        mouvements = mouvements.filter(produit_id=produit_id)
    mouvements = mouvements[:limit]
    return [
        {
            "id": m.id,
            "produit": m.produit.nom,
            "type": m.type_mouvement,
            "quantite": m.quantite,
            "motif": m.motif,
            "utilisateur": m.utilisateur.username,
            "date": m.created_at.isoformat(),
        }
        for m in mouvements
    ]


# ========== SITE PARAMETERS ENDPOINTS ==========
@api.get("/parametres", response=ParametresSiteOut, auth=None)
def get_parametres(request):
    params = ParametresSite.get_instance()
    logo_url = None
    if params.logo:
        logo_url = request.build_absolute_uri(params.logo.url)
    return {
        "nom_site": params.nom_site,
        "logo_url": logo_url,
        "email_contact": params.email_contact,
        "telephone_contact": params.telephone_contact,
        "adresse_siege": params.adresse_siege,
        "footer_texte": params.footer_texte,
        "couleur_primaire": params.couleur_primaire,
    }


@api.post("/parametres/logo")
def upload_logo(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    import base64
    from django.core.files.base import ContentFile

    params = ParametresSite.get_instance()
    from sghi.file_security import scan_file_content

    logo = request.FILES.get("logo")
    if not logo:
        return {"success": False, "error": "Fichier logo requis"}
    raw = logo.read()
    ok, msg = scan_file_content(raw, logo.name)
    if not ok:
        return {"success": False, "error": msg}
    ext = logo.name.split(".")[-1].lower() if "." in logo.name else "png"
    if ext not in ("png", "jpg", "jpeg", "gif", "webp"):
        ext = "png"
    params.logo.save(logo.name, ContentFile(raw), save=False)
    params.logo_base64 = f"data:image/{ext};base64,{base64.b64encode(raw).decode()}"
    params.save()
    return {
        "success": True,
        "logo_url": absolute_media_url(params.logo.url, request) if params.logo else None,
        "nom_site": params.nom_site,
    }


@api.put("/parametres")
def update_parametres(request, payload: ParametresSiteSchema):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    params = ParametresSite.get_instance()
    params.nom_site = payload.nom_site
    params.email_contact = payload.email_contact
    params.telephone_contact = payload.telephone_contact
    params.adresse_siege = payload.adresse_siege
    params.footer_texte = payload.footer_texte
    if payload.couleur_primaire:
        params.couleur_primaire = payload.couleur_primaire
    params.save()
    return {
        "success": True,
        "nom_site": params.nom_site,
        "logo_url": absolute_media_url(params.logo.url, request) if params.logo else None,
    }


# ========== BILLING ENDPOINTS ==========
try:
    from billing.api import router as billing_router

    api.add_router("/billing/", billing_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Billing router : %s", e)

# ========== LABORATORY ENDPOINTS ==========
try:
    from laboratory.api import router as laboratory_router

    api.add_router("/laboratory/", laboratory_router)
    api.add_router("/laboratoire/", laboratory_router, url_name_prefix="fr_")
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Laboratory router : %s", e)

# ========== CLINICAL PRESCRIPTIONS ==========
try:
    from clinical.prescriptions_api import router as prescriptions_router

    api.add_router("/clinical/", prescriptions_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Prescriptions router : %s", e)

# ========== RH ENDPOINTS ==========
try:
    from rh.api import router as rh_router

    api.add_router("/rh/", rh_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — RH router : %s", e)

# ========== INSCRIPTION PATIENT ==========
try:
    from clinical.register_api import router as register_router

    api.add_router("/", register_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Register router : %s", e)

try:
    from clinical.setup_api import router as setup_router

    api.add_router("/", setup_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Setup router : %s", e)

try:
    from clinical.public_api import router as public_router

    api.add_router("/public/", public_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Public API router : %s", e)

try:
    from clinical.consultation_api import router as consultation_router

    api.add_router("/consultations/", consultation_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Consultation router : %s", e)

try:
    from clinical.infirmerie_api import router as infirmerie_router

    api.add_router("/infirmerie/", infirmerie_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Infirmerie router : %s", e)

try:
    from clinical.agenda_api import router as agenda_router

    api.add_router("/agenda/", agenda_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Agenda router : %s", e)

try:
    from clinical.pharmacy_orders_api import router as pharmacy_orders_router

    api.add_router("/pharmacy/", pharmacy_orders_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Pharmacy orders router : %s", e)

try:
    from clinical.mobile_api import router as mobile_router

    api.add_router("/mobile/", mobile_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Mobile router : %s", e)

try:
    from clinical.fhir_api import router as fhir_router

    api.add_router("/fhir/", fhir_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — FHIR router : %s", e)

try:
    from clinical.hl7_api import router as hl7_router

    api.add_router("/hl7/", hl7_router)
    from clinical.admin_users_api import router as admin_users_router
    from clinical.password_reset_api import router as password_router

    api.add_router("/admin/", admin_users_router)
    api.add_router("/auth/", password_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — HL7 router : %s", e)

# ========== STATISTIQUES ==========
try:
    from clinical.statistics_api import router as statistics_router
    api.add_router("/statistiques/", statistics_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Statistics router : %s", e)


# ========== DASHBOARD STATS ==========
@api.get("/dashboard/stats", response={200: dict, 401: dict, 403: dict})
def get_dashboard_stats(request):
    """Stats filtrées par rôle/utilisateur (cache keyée)."""
    from sghi.api_auth import require_staff, get_request_user, get_user_role

    _, status, body = require_staff(request)
    if status:
        return Status(status, body)

    user = get_request_user(request)
    role = get_user_role(user) if user else None

    from clinical.models import Patient, Lit, Hospitalisation
    from pharmacy.models import ProduitPharmaceutique
    from laboratory.models import Examen
    from billing.models import Facture

    qs_hosp = Hospitalisation.objects.filter(statut="ACTIVE")
    qs_lits = Lit.objects.all()
    qs_patients = Patient.objects.all()
    qs_examen = Examen.objects.filter(
        statut__in=["PRESCRIT", "EN_COURS", "AFFECTE", "ANALYSE"]
    )
    qs_factures = Facture.objects.all()
    qs_produits_critiques = ProduitPharmaceutique.objects.filter(est_actif=True)

    # Filtrage minimal (sans casser l’existant):
    # - PATIENT: stats basées sur son identité (ex: ses examens) — mais l’endpoint exige staff, donc on ne gère pas PATIENT ici.
    # - Autres rôles: on peut affiner selon ce que votre RBAC expose. Pour l’instant, on segmente par rôle uniquement.
    if role in ("MEDECIN", "BIOLOGISTE", "LABORANTIN"):
        # Tentative d’isolation par médecin référent/medecin lié aux examens
        qs_hosp = qs_hosp.filter(medecin_referent__user_id=user.id)
        qs_examen = qs_examen.filter(medecin__user_id=user.id)

    if role in ("PHARMACIEN",):
        # Pas de champ pharmacie->utilisateur dans ce scope, on limite au stock critique.
        pass

    if role in ("SECRETaire", "SECRETAIRE"):
        # Pas de mapping direct trouvé ici; on laisse global, mais filtré cache par rôle.
        pass

    # Calculs (100% ORM)
    total_lits = qs_lits.count()
    lits_occupes = qs_lits.filter(occupe=True).count()
    taux_occupation = int((lits_occupes / total_lits * 100)) if total_lits > 0 else 0

    from django.db.models import F
    from django.utils import timezone

    produits_critiques = qs_produits_critiques.filter(
        quantite_stock__lte=F("seuil_alerte"),
        date_peremption__gte=timezone.localdate(),
    ).count()
    # Note: ProduitPharmaceutique.est_critique() semble méthode python; on conserve un comptage conservateur.
    # Si est_perime/critique sont des méthodes, on ne peut pas les convertir proprement ici sans refacto modèle.

    factures_payees = qs_factures.filter(statut="PAYEE").count()
    examens_attente = qs_examen.count()
    hospitalisations_actives = qs_hosp.count()
    total_patients = qs_patients.count()

    data = {
        "total_patients": total_patients,
        "lits_occupes": lits_occupes,
        "total_lits": total_lits,
        "taux_occupation": taux_occupation,
        "hospitalisations_actives": hospitalisations_actives,
        "produits_critiques": produits_critiques,
        "factures_payees": factures_payees,
        "examens_en_attente": examens_attente,
        "role": role,
    }
    return data


# Stockage temporaire des codes MFA — utilise sghi.security
@api.post("/send-mfa", auth=None)
def send_mfa_code(request, payload: MFASendSchema):
    from django.contrib.auth.models import User
    from sghi.security import generer_code_mfa, envoyer_code_mfa
    from sghi.mfa_store import normalize_email, store_pending_login, get_pending_user_id
    from sghi.brute_force_protection import check_mfa_lockout, lockout_message

    email = normalize_email(payload.email)
    if not email:
        return {"success": False, "error": "Email requis"}

    locked, retry = check_mfa_lockout(email)
    if locked:
        raise HttpError(429, lockout_message(retry, "l'envoi de code MFA"))

    user = User.objects.filter(email__iexact=email).first()
    if not user:
        return {"success": False, "error": "Utilisateur introuvable"}

    uid = get_pending_user_id(email) or user.id
    code = generer_code_mfa()
    store_pending_login(email, uid, code)
    if envoyer_code_mfa(email, code):
        return {"success": True, "message": "Code renvoyé"}
    return {"success": False, "error": "Erreur envoi email"}


@api.post("/verify-mfa", response={200: dict, 401: dict}, auth=None)
def verify_mfa(request, payload: MFAVerifySchema):
    from django.contrib.auth.models import User
    from sghi.security import verifier_code_mfa
    from sghi.mfa_store import normalize_email, verify_and_consume_pending
    from sghi.brute_force_protection import (
        check_mfa_lockout,
        record_mfa_failure,
        clear_mfa_attempts,
        lockout_message,
    )

    email = normalize_email(payload.email)
    code = (payload.code or "").strip()
    if not email or not code:
        return 401, {"success": False, "error": "Email et code requis"}

    locked, retry = check_mfa_lockout(email)
    if locked:
        raise HttpError(429, lockout_message(retry, "la vérification MFA"))

    user_id, err = verify_and_consume_pending(email, code)
    user = None
    if user_id:
        user = get_object_or_404(User, id=user_id)
    elif verifier_code_mfa(email, code):
        user = User.objects.filter(email__iexact=email).first()
    if not user:
        locked, retry = record_mfa_failure(email)
        if locked:
            raise HttpError(429, lockout_message(retry, "la vérification MFA"))
        return 401, {"success": False, "error": err or "Code invalide ou expiré"}
    clear_mfa_attempts(email)
    django_login(request, user)
    return _complete_login_response(request, user)


@api.get("/reports/summary")
def get_reports_summary(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    from clinical.models import Patient, Lit, Hospitalisation
    from pharmacy.models import ProduitPharmaceutique
    from billing.models import Facture
    from laboratory.models import Examen

    factures = Facture.objects.all()
    total_ca = sum(
        float(f.montant_apres_reduction) for f in factures.filter(statut="PAYEE")
    )
    en_attente = factures.filter(
        statut__in=["EN_ATTENTE", "PARTIELLEMENT_PAYEE"]
    ).count()
    examens_en_cours = Examen.objects.filter(
        statut__in=["PRESCRIT", "EN_COURS"]
    ).count()
    produits_critiques = len(
        [
            p
            for p in ProduitPharmaceutique.objects.filter(est_actif=True)
            if p.est_critique()
        ]
    )

    return {
        "total_patients": Patient.objects.count(),
        "hospitalisations_actives": Hospitalisation.objects.filter(
            statut="ACTIVE"
        ).count(),
        "lits_occupes": Lit.objects.filter(occupe=True).count(),
        "total_lits": Lit.objects.count(),
        "factures_total": factures.count(),
        "factures_en_attente": en_attente,
        "chiffre_affaires": total_ca,
        "examens_en_cours": examens_en_cours,
        "produits_critiques": produits_critiques,
    }


def _compute_notifications():
    """Calcule les alertes opérationnelles (stock, occupation des lits, examens en
    attente). Extrait en fonction réutilisable par /notifications ET par le flux SSE,
    pour ne pas dupliquer la même logique deux fois."""
    from pharmacy.models import ProduitPharmaceutique
    from clinical.models import Lit
    from laboratory.models import Examen

    notifs = []
    produits_critiques = [
        p
        for p in ProduitPharmaceutique.objects.filter(est_actif=True)
        if p.est_critique()
    ]
    if produits_critiques:
        notifs.append(
            {
                "type": "warning",
                "title": "Stock pharmacie critique",
                "message": f"{len(produits_critiques)} produit(s) sous le seuil d'alerte",
            }
        )
    total_lits = Lit.objects.count()
    occupes = Lit.objects.filter(occupe=True).count()
    if total_lits and occupes / total_lits > 0.9:
        notifs.append(
            {
                "type": "error",
                "title": "Taux d'occupation élevé",
                "message": f"{int(occupes / total_lits * 100)}% des lits occupés",
            }
        )
    examens_attente = Examen.objects.filter(statut__in=["PRESCRIT", "EN_COURS"]).count()
    if examens_attente:
        notifs.append(
            {
                "type": "info",
                "title": "Examens en attente",
                "message": f"{examens_attente} examen(s) à traiter au laboratoire",
            }
        )
    return notifs


@api.get("/notifications")
def get_notifications(request):
    from sghi.api_auth import require_staff

    _, status, body = require_staff(request)
    if status:
        return status, body
    return _compute_notifications()


@api.get("/audit-logs")
def get_audit_logs(request, limit: int = 100):
    from sghi.api_auth import require_roles
    from clinical.models import AuditLog

    user, status, body = require_roles(request, "SUPER_ADMIN", "ADMIN")
    if status:
        return status, body

    logs = AuditLog.objects.select_related("user").all()[:limit]
    return [
        {
            "id": log.id,
            "user": log.user.username if log.user else "Anonyme",
            "role": log.role,
            "action": log.action,
            "path": log.path,
            "method": log.method,
            "ip_address": log.ip_address,
            "status_code": log.status_code,
            "created_at": log.created_at.isoformat(),
        }
        for log in logs
    ]


@api.post("/sync/push")
def sync_push(request, payload: SyncPushIn):
    """Sync offline mobile + enregistrement token push FCM."""
    from clinical.extended_models import PushDeviceToken
    from sghi.api_auth import get_request_user

    if payload.action == "register_token":
        user = get_request_user(request)
        if not user:
            return 401, {"success": False, "error": "Authentification requise"}
        token = payload.token
        if not token:
            return {"success": False, "error": "Token requis"}
        PushDeviceToken.objects.update_or_create(
            token=token,
            defaults={
                "user": user,
                "platform": payload.platform or "android",
                "actif": True,
            },
        )
        return {"success": True, "message": "Token push enregistré"}

    entity = payload.entity
    data = payload.data or {}
    if entity == "patient":
        from ninja.errors import HttpError

        raise HttpError(
            400,
            "Utilisez POST /api/v1/register/patient pour créer un compte patient.",
        )
    return {"success": False, "error": "Entité non supportée"}


# ========== EXPORT ENDPOINTS ==========
@api.get("/export/hospitalisations")
def export_hospitalisations(request):  # noqa: F811
    """Export CSV des hospitalisations"""
    from clinical.models import Hospitalisation

    # Respect strict des permissions (RBAC)
    if not request.user.is_authenticated:
        return {"error": "Non authentifié"}

    # Vérifier rôle (seul admin/super-admin peut exporter)
    role = getattr(request.user, "role", None)
    if not role or role.role not in ["SUPER_ADMIN", "ADMIN"]:
        return {"error": "Permission refusée"}

    queryset = Hospitalisation.objects.select_related(
        "patient", "lit__chambre__service", "medecin_referent__user"
    ).all()

    return HospitalisationExporter.export_hospitalisations(queryset)


@api.get("/export/pharmacy/produits")
def export_pharmacy_produits(request):
    from pharmacy.models import ProduitPharmaceutique

    queryset = ProduitPharmaceutique.objects.select_related("fournisseur").filter(
        est_actif=True
    )
    return PharmacyExporter.export_produits(queryset)


@api.get("/export/pharmacy/mouvements")
def export_pharmacy_mouvements(request):
    from pharmacy.models import MouvementStock

    queryset = MouvementStock.objects.select_related("produit", "utilisateur").all()
    return PharmacyExporter.export_mouvements(queryset)


@api.get("/export/laboratoire/examens")
def export_laboratoire_examens(request):
    from laboratory.models import Examen

    queryset = Examen.objects.select_related(
        "patient", "type_examen", "medecin__user"
    ).all()
    return LaboratoryExporter.export_examens(queryset)


@api.get("/export/factures")
def export_factures(request):
    from billing.models import Facture

    queryset = Facture.objects.select_related("patient").all()
    return BillingExporter.export_factures(queryset)


# pagination — consultations : voir clinical/consultation_api.py (router /consultations/)

from django.core.paginator import Paginator, EmptyPage, PageNotAnInteger  # noqa: E402


class PaginationSchema(Schema):
    page: int = 1
    page_size: int = 20


# ========== LABORANTIN ENDPOINTS ==========
try:
    from clinical.laborantin_api import router as laborantin_router

    api.add_router("/laborantin/", laborantin_router)
except ImportError as e:
    logger.error("ROUTEUR NON CHARGÉ — Laborantin router : %s", e)


# ========== PARAMÈTRES PATIENT (compte mobile money) ==========
api.add_router("/", patient_settings_router)


# ========== IA ASSISTANT ENDPOINTS ==========
@api.get("/medecin/suggestion-ia")
def suggestion_ia(request, diagnostic: str):
    """Suggère une prescription basée sur le diagnostic (CIM-10)"""
    from clinical.ai_assistant import suggerer_prescription

    suggestion = suggerer_prescription(diagnostic)
    return {"suggestion": suggestion}


@api.get("/medecin/rendez-vous-prioritaires")
def rendez_vous_prioritaires(request):
    """Retourne les rendez-vous du médecin triés par priorité IA"""
    from sghi.api_auth import get_request_user, get_user_role
    from clinical.models import RendezVous

    user = get_request_user(request)
    role = get_user_role(user)

    if role not in ["MEDECIN", "ADMIN", "SUPER_ADMIN"]:
        return {"error": "Accès réservé aux médecins"}

    # Récupérer les rendez-vous du médecin
    rdvs = RendezVous.objects.filter(
        medecin__user=user,
        date_heure__gte=datetime.now(),
        statut__in=["CONFIRME", "EN_ATTENTE"],
    ).select_related("patient")

    resultats = []
    for rdv in rdvs:
        age = 0
        if rdv.patient.date_naissance:
            today = datetime.now().date()
            age = today.year - rdv.patient.date_naissance.year
            if (today.month, today.day) < (
                rdv.patient.date_naissance.month,
                rdv.patient.date_naissance.day,
            ):
                age -= 1

        resultats.append(
            {
                "id": rdv.id,
                "patient": f"{rdv.patient.nom} {rdv.patient.prenom}",
                "patient_id": rdv.patient.id,
                "motif": rdv.motif,
                "date_heure": rdv.date_heure.isoformat(),
                "age": age,
                "statut": rdv.statut,
            }
        )

    from clinical.ai_assistant import prioriser_rendez_vous

    return prioriser_rendez_vous(resultats)

# ========== PROFIL UTILISATEUR ==========

@api.get("/profile")
def get_profile(request):
    """Récupérer le profil de l'utilisateur connecté"""
    from sghi.api_auth import get_request_user, get_user_role
    from clinical.models import Patient, Medecin
    
    user = get_request_user(request)
    if not user:
        return {"error": "Non authentifié"}
    
    role = get_user_role(user)
    profile = {"id": user.id, "username": user.username, "email": user.email, "role": role}
    
    # Si c'est un patient
    if role == 'PATIENT' or hasattr(user, 'patient_profile'):
        patient = getattr(user, 'patient_profile', None)
        if patient:
            profile["nom"] = patient.nom
            profile["prenom"] = patient.prenom
            profile["telephone"] = patient.telephone
            profile["photo"] = absolute_media_url(patient.photo.url, request) if patient.photo else None
            profile["patient_id"] = patient.id
            profile["identifiant"] = f"SGHI-{str(patient.uuid).split('-')[0].upper()}"
    
    # Si c'est un médecin
    if hasattr(user, 'medecin_profile'):
        medecin = user.medecin_profile
        if medecin:
            profile["nom"] = medecin.user.last_name
            profile["prenom"] = medecin.user.first_name
            profile["telephone"] = medecin.telephone
            profile["specialite"] = medecin.specialite
            profile["photo"] = absolute_media_url(medecin.photo.url, request) if medecin.photo else None
    
    return profile


class ProfileUpdateIn(Schema):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    nom: Optional[str] = None
    prenom: Optional[str] = None
    telephone: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    password: Optional[str] = None


@api.put("/profile")
def update_profile(request, payload: ProfileUpdateIn):
    """Mettre à jour le profil de l'utilisateur"""
    from django.contrib.auth.models import User
    from clinical.models import Patient
    from sghi.api_auth import get_request_user, get_user_role, audit_entity_change

    user = get_request_user(request)
    if not user:
        return 400, {"success": False, "error": "Non authentifié"}

    role = get_user_role(user)

    first_name = payload.first_name or payload.prenom
    last_name = payload.last_name or payload.nom
    nom = payload.nom or last_name
    prenom = payload.prenom or first_name
    telephone = payload.telephone or payload.phone
    new_email = (payload.email or '').strip().lower() or None

    if new_email:
        if User.objects.filter(email__iexact=new_email).exclude(id=user.id).exists():
            return 400, {"success": False, "error": "Cet email est déjà utilisé"}
        if Patient.objects.filter(email__iexact=new_email).exclude(user_id=user.id).exists():
            return 400, {"success": False, "error": "Cet email est déjà utilisé"}

    if new_email:
        user.email = new_email
    if first_name:
        user.first_name = first_name
    if last_name:
        user.last_name = last_name
    if payload.password:
        user.set_password(payload.password)
    user.save()

    # Mettre à jour le patient (rôle PATIENT uniquement)
    if role == 'PATIENT':
        patient = getattr(user, 'patient_profile', None)
        if patient:
            old = {
                "nom": patient.nom,
                "prenom": patient.prenom,
                "telephone": patient.telephone,
                "email": patient.email,
            }
            if nom:
                patient.nom = nom
            if prenom:
                patient.prenom = prenom
            if telephone:
                patient.telephone = telephone
            if new_email is not None:
                patient.email = new_email
            patient.save()
            try:
                audit_entity_change(
                    user, "PROFIL_PATIENT_MODIFIE", "Patient", patient.id,
                    old, {"nom": patient.nom, "prenom": patient.prenom, "telephone": patient.telephone, "email": patient.email},
                    request,
                )
            except Exception:
                pass

    # Mettre à jour le médecin
    elif role == 'MEDECIN':
        medecin = getattr(user, 'medecin_profile', None)
        if medecin:
            if telephone:
                medecin.telephone = telephone
            if new_email:
                medecin.email = new_email
            medecin.save()
    
    return {"success": True, "message": "Profil mis à jour"}


@api.post("/profile/photo")
def upload_profile_photo(request):
    """Upload de la photo de profil pour TOUS les rôles"""
    from sghi.api_auth import get_request_user, get_user_role
    
    user = get_request_user(request)
    if not user:
        return {"success": False, "error": "Non authentifié"}
    
    photo = request.FILES.get('photo')
    if not photo:
        return {"success": False, "error": "Fichier photo requis"}
    
    # Vérifier le type
    if not photo.content_type.startswith('image/'):
        return {"success": False, "error": "Format non supporté. Utilisez une image."}
    
    # Limiter la taille (5MB)
    if photo.size > 5 * 1024 * 1024:
        return {"success": False, "error": "Fichier trop volumineux (max 5MB)"}
    
    role = get_user_role(user)
    photo_url = None
    
    # ⬇️ 1. PATIENT ⬇️
    if role == 'PATIENT' or hasattr(user, 'patient_profile'):
        patient = getattr(user, 'patient_profile', None)
        if patient:
            if patient.photo:
                try:
                    patient.photo.delete(save=False)
                except Exception:
                    pass
            patient.photo = photo
            patient.save()
            photo_url = absolute_media_url(patient.photo.url, request) if patient.photo else None
            return {
                "success": True,
                "photo_url": photo_url,
                "message": "Photo de profil mise à jour"
            }
    
    # ⬇️ 2. MÉDECIN ⬇️
    if hasattr(user, 'medecin_profile'):
        medecin = user.medecin_profile
        if medecin:
            if medecin.photo:
                try:
                    medecin.photo.delete(save=False)
                except Exception:
                    pass
            medecin.photo = photo
            medecin.save()
            photo_url = absolute_media_url(medecin.photo.url, request) if medecin.photo else None
            return {
                "success": True,
                "photo_url": photo_url,
                "message": "Photo de profil mise à jour"
            }
    
    # ⬇️ 3. ADMIN / SUPER_ADMIN / AUTRES RÔLES ⬇️
    # Utiliser PhotoProfil pour tous les autres utilisateurs
    try:
        photo_profil, created = PhotoProfil.objects.get_or_create(user=user)
        if photo_profil.photo:
            try:
                photo_profil.photo.delete(save=False)
            except Exception:  # noqa: E722
                pass
        photo_profil.photo = photo
        photo_profil.save()
        photo_url = absolute_media_url(photo_profil.photo.url, request) if photo_profil.photo else None
        return {
            "success": True,
            "photo_url": photo_url,
            "message": "Photo de profil mise à jour"
        }
    except Exception as e:
        return {
            "success": False, 
            "error": f"Erreur lors de l'enregistrement: {str(e)}"
        }
    
@api.get("/me")
def get_current_user(request):
    from sghi.api_auth import get_request_user
    from clinical.models import Patient, Medecin, PhotoProfil
    
    user = get_request_user(request)
    if not user:
        return {"error": "Non authentifié"}
    
    data = {
        "id": user.id,
        "username": user.username,
        "email": user.email,
        "first_name": user.first_name,
        "last_name": user.last_name,
        "is_staff": user.is_staff,
    }
    
    # Patient
    if hasattr(user, 'patient_profile'):
        patient = user.patient_profile
        data["patient_id"] = patient.id
        data["nom"] = patient.nom
        data["prenom"] = patient.prenom
        data["telephone"] = patient.telephone
        data["photo"] = absolute_media_url(patient.photo.url, request) if patient.photo else None
        data["role"] = "PATIENT"
        data["identifiant"] = f"SGHI-{str(patient.uuid).split('-')[0].upper()}"
    
    # Médecin
    if hasattr(user, 'medecin_profile'):
        medecin = user.medecin_profile
        data["nom"] = medecin.user.last_name
        data["prenom"] = medecin.user.first_name
        data["telephone"] = medecin.telephone
        data["photo"] = absolute_media_url(medecin.photo.url, request) if medecin.photo else None
        data["role"] = "MEDECIN"
    
    # Rôle depuis Role
    if hasattr(user, 'role'):
        data["role"] = user.role.role
    
    # ⬇️ Si pas de photo dans patient/medecin, vérifier PhotoProfil ⬇️
    if not data.get("photo"):
        try:
            photo_profil = PhotoProfil.objects.filter(user=user).first()
            if photo_profil and photo_profil.photo:
                data["photo"] = absolute_media_url(photo_profil.photo.url, request)
        except Exception as e:
            import logging
            logging.getLogger(__name__).warning(
                '/me: échec récupération URL photo profil pour user=%s (%s)', user.id, e
            )

    return data