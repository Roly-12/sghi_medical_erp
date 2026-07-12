from ninja import Router
from django.contrib.auth.models import User
from .statistics_service import live_user_stats, live_role_stats
from .statistics_models import StatistiquesUtilisateur
from sghi.api_auth import require_auth, require_staff

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema

class StatistiquesOut(Schema):
    user_id: int
    username: str
    nb_consultations: int
    nb_consultations_ce_mois: int
    nb_rdv: int
    nb_rdv_ce_mois: int
    nb_prescriptions: int
    nb_prescriptions_ce_mois: int
    nb_hospitalisations: int
    nb_hospitalisations_actives: int
    nb_examens: int
    nb_examens_ce_mois: int
    total_factures: float
    total_factures_ce_mois: float
    derniere_activite: str
    metriques_personnalisees: dict


class StatistiquesRoleOut(Schema):
    role: str
    total_utilisateurs: int
    nb_consultations_total: int
    nb_consultations_ce_mois: int
    nb_rdv_total: int
    nb_rdv_ce_mois: int
    nb_prescriptions_total: int
    nb_prescriptions_ce_mois: int
    nb_hospitalisations_actives: int
    total_factures: float
    total_factures_ce_mois: float


# ========== ENDPOINTS ==========

@router.get("/mes-statistiques")
def get_mes_statistiques(request):
    """Récupérer les statistiques de l'utilisateur connecté (données réelles en base)."""
    user, st, body = require_auth(request)
    if st:
        return st, body
    return live_user_stats(user)


@router.get("/role/{role}")
def get_statistiques_role(request, role: str):
    """Statistiques agrégées par rôle — comptage réel en base."""
    user, st, body = require_staff(request)
    if st:
        return st, body

    roles_valides = [
        "ADMIN", "SUPER_ADMIN", "MEDECIN", "PHARMACIEN", "SECRETAIRE",
        "PATIENT", "INFIRMIER", "LABORANTIN", "BIOLOGISTE", "COMPTABLE",
    ]
    if role.upper() not in roles_valides:
        return {"success": False, "error": "Rôle invalide"}

    return live_role_stats(role)


@router.get("/{user_id}")
def get_statistiques_user(request, user_id: int):
    """Récupérer les statistiques d'un utilisateur"""
    user, st, body = require_staff(request)
    if st:
        return st, body

    from django.shortcuts import get_object_or_404

    target_user = get_object_or_404(User, id=user_id)
    return live_user_stats(target_user)


@router.post("/{user_id}/reset-mensuel")
def reset_statistiques_mensuelles(request, user_id: int):
    """Réinitialiser les compteurs mensuels"""
    user, st, body = require_staff(request)
    if st:
        return st, body

    from django.shortcuts import get_object_or_404

    target_user = get_object_or_404(User, id=user_id)
    stats = get_object_or_404(StatistiquesUtilisateur, user=target_user)
    stats.reset_mensuel()

    return {"success": True, "message": "Compteurs mensuels réinitialisés"}