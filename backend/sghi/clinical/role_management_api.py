"""API pour la gestion des rôles par l'administrateur"""

from ninja import Router
from typing import List, Optional
from django.shortcuts import get_object_or_404
from django.db import transaction
from django.contrib.auth.models import User
from .models import Role, Medecin, Service
from sghi.api_auth import require_roles, get_request_user

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema


class RoleUpdateSchema(Schema):
    role: str
    service_id: Optional[int] = None


class RoleOut(Schema):
    user_id: int
    username: str
    email: str
    role: str
    service: Optional[str] = None
    service_id: Optional[int] = None


class MedecinCreationSchema(Schema):
    user_id: int
    specialite: str
    telephone: str
    numero_ordre: Optional[str] = ""
    service_id: Optional[int] = None


# ========== ENDPOINTS ==========


@router.get("/roles", response=List[RoleOut])
def list_all_roles(request):
    """Lister tous les utilisateurs avec leurs rôles (admin uniquement)"""
    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    roles = Role.objects.select_related("user", "service").all()
    return [
        {
            "user_id": r.user.id,
            "username": r.user.username,
            "email": r.user.email,
            "role": r.role,
            "service": r.service.nom if r.service else None,
            "service_id": r.service.id if r.service else None,
        }
        for r in roles
    ]


@router.get("/roles/{user_id}", response=RoleOut)
def get_user_role(request, user_id: int):
    """Récupérer le rôle d'un utilisateur (admin uniquement)"""
    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    user = get_object_or_404(User, id=user_id)
    role = get_object_or_404(Role, user=user)

    return {
        "user_id": role.user.id,
        "username": role.user.username,
        "email": role.user.email,
        "role": role.role,
        "service": role.service.nom if role.service else None,
        "service_id": role.service.id if role.service else None,
    }


@router.put("/roles/{user_id}")
@transaction.atomic
def update_user_role(request, user_id: int, payload: RoleUpdateSchema):
    """Mettre à jour le rôle d'un utilisateur (admin uniquement)"""
    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    user = get_object_or_404(User, id=user_id)
    role = get_object_or_404(Role, user=user)

    # Vérifier que le rôle est valide
    valid_roles = [
        "SUPER_ADMIN",
        "ADMIN",
        "SECRETAIRE",
        "MEDECIN",
        "INFIRMIER",
        "PHARMACIEN",
        "LABORANTIN",
        "BIOLOGISTE",
        "PATIENT",
    ]
    if payload.role not in valid_roles:
        return {"success": False, "error": "Rôle invalide"}

    # Sauvegarder l'ancien rôle pour comparaison
    old_role = role.role

    # Mettre à jour le rôle
    role.role = payload.role

    # Mettre à jour le service si fourni
    if payload.service_id:
        service = get_object_or_404(Service, id=payload.service_id)
        role.service = service
    elif payload.service_id is None:
        role.service = None

    role.save()

    # Configurer automatiquement l'accès aux interfaces spécifiques
    _configure_role_access(user, payload.role, old_role)

    return {
        "success": True,
        "message": f"Rôle mis à jour: {payload.role}",
        "role": role.role,
        "service": role.service.nom if role.service else None,
        "dashboard_url": _get_role_dashboard_url(payload.role),
    }


def _configure_role_access(user, new_role, old_role):
    """Configure automatiquement l'accès aux interfaces spécifiques selon le rôle"""
    from django.contrib.auth.models import Permission
    from django.contrib.contenttypes.models import ContentType

    # Mapping des rôles vers les permissions et interfaces
    role_permissions = {
        "SUPER_ADMIN": ["all"],
        "ADMIN": ["view_dashboard", "manage_users", "view_reports", "manage_settings"],
        "SECRETAIRE": [
            "view_dashboard",
            "manage_appointments",
            "view_patients",
            "manage_billing",
        ],
        "MEDECIN": [
            "view_dashboard",
            "manage_consultations",
            "manage_prescriptions",
            "view_patients",
        ],
        "INFIRMIER": [
            "view_dashboard",
            "manage_nursing",
            "view_patients",
            "manage_vitals",
        ],
        "PHARMACIEN": [
            "view_dashboard",
            "manage_pharmacy",
            "manage_inventory",
            "view_prescriptions",
        ],
        "LABORANTIN": [
            "view_dashboard",
            "manage_samples",
            "manage_results",
            "manage_inventory",
        ],
        "BIOLOGISTE": [
            "view_dashboard",
            "manage_results",
            "validate_results",
            "manage_samples",
        ],
        "PATIENT": ["view_own_records", "book_appointments", "view_prescriptions"],
    }

    # Nettoyer les permissions de l'ancien rôle
    if old_role in role_permissions:
        _remove_role_permissions(user, old_role)

    # Ajouter les permissions du nouveau rôle
    if new_role in role_permissions:
        _add_role_permissions(user, new_role)


def _remove_role_permissions(user, role):
    """Supprime les permissions spécifiques à un rôle"""
    # Cette fonction peut être étendue pour gérer les permissions Django natives
    pass


def _add_role_permissions(user, role):
    """Ajoute les permissions spécifiques à un rôle"""
    # Cette fonction peut être étendue pour gérer les permissions Django natives
    pass


def _get_role_dashboard_url(role):
    """Retourne l'URL du dashboard spécifique au rôle"""
    role_dashboards = {
        "SUPER_ADMIN": "/admin/dashboard",
        "ADMIN": "/admin/dashboard",
        "SECRETAIRE": "/secretariat/dashboard",
        "MEDECIN": "/medecin/dashboard",
        "INFIRMIER": "/infirmier/dashboard",
        "PHARMACIEN": "/pharmacie/dashboard",
        "LABORANTIN": "/laborantin/dashboard",
        "BIOLOGISTE": "/biologiste/dashboard",
        "PATIENT": "/patient/dashboard",
    }
    return role_dashboards.get(role, "/dashboard")


@router.post("/medecins")
@transaction.atomic
def create_medecin_profile(request, payload: MedecinCreationSchema):
    """Créer un profil médecin pour un utilisateur (admin uniquement)"""
    _, st, body = require_roles(request, "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    user = get_object_or_404(User, id=payload.user_id)

    # Vérifier si le profil médecin existe déjà
    if Medecin.objects.filter(user=user).exists():
        return {"success": False, "error": "Profil médecin existe déjà"}

    # Créer le profil médecin
    medecin = Medecin.objects.create(
        user=user,
        specialite=payload.specialite,
        telephone=payload.telephone,
        numero_ordre=payload.numero_ordre or "",
    )

    # Mettre à jour le rôle
    role = get_object_or_404(Role, user=user)
    role.role = "MEDECIN"
    if payload.service_id:
        service = get_object_or_404(Service, id=payload.service_id)
        role.service = service
    role.save()

    return {
        "success": True,
        "message": "Profil médecin créé avec succès",
        "medecin_id": medecin.id,
    }


@router.get("/services")
def list_services(request):
    """Lister tous les services (admin/staff)"""
    _, st, body = require_roles(
        request, "ADMIN", "SUPER_ADMIN", "SECRETAIRE", "MEDECIN"
    )
    if st:
        return st, body

    from .models import Service

    services = Service.objects.select_related("batiment").all()
    return [
        {
            "id": s.id,
            "nom": s.nom,
            "batiment": s.batiment.nom if s.batiment else None,
        }
        for s in services
    ]
