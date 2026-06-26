from ninja import Router
from typing import Optional
from .statistics_models import StatistiquesUtilisateur
from django.contrib.auth.models import User
from django.db.models import Sum
from sghi.api_auth import require_auth, require_staff, get_user_role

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
    """Récupérer les statistiques de l'utilisateur connecté"""
    user, st, body = require_auth(request)
    if st:
        return body  # Retourne directement l'erreur sans schéma

    stats, created = StatistiquesUtilisateur.objects.get_or_create(user=user)

    return {
        "user_id": stats.user.id,
        "username": stats.user.username,
        "nb_consultations": stats.nb_consultations,
        "nb_consultations_ce_mois": stats.nb_consultations_ce_mois,
        "nb_rdv": stats.nb_rdv,
        "nb_rdv_ce_mois": stats.nb_rdv_ce_mois,
        "nb_prescriptions": stats.nb_prescriptions,
        "nb_prescriptions_ce_mois": stats.nb_prescriptions_ce_mois,
        "nb_hospitalisations": stats.nb_hospitalisations,
        "nb_hospitalisations_actives": stats.nb_hospitalisations_actives,
        "nb_examens": stats.nb_examens,
        "nb_examens_ce_mois": stats.nb_examens_ce_mois,
        "total_factures": float(stats.total_factures),
        "total_factures_ce_mois": float(stats.total_factures_ce_mois),
        "derniere_activite": stats.derniere_activite.isoformat(),
        "metriques_personnalisees": stats.metriques_personnalisees,
    }


@router.get("/statistiques/role/{role}")
def get_statistiques_role(request, role: str):
    """Récupérer les statistiques agrégées par rôle"""
    from django.contrib.auth.models import User

    user, st, body = require_staff(request)
    if st:
        return body  # Retourne directement l'erreur sans schéma

    roles_valides = ["ADMIN", "SUPER_ADMIN", "MEDECIN", "PHARMACIEN", "SECRETAIRE", "PATIENT", "INFIRMIER", "LABORANTIN", "BIOLOGISTE"]
    if role.upper() not in roles_valides:
        return {"success": False, "error": "Rôle invalide"}

    users_with_role = []
    for u in User.objects.filter(is_active=True):
        user_role = get_user_role(u)
        if user_role == role.upper():
            users_with_role.append(u)

    stats_role = StatistiquesUtilisateur.objects.filter(user__in=users_with_role)

    return {
        "role": role.upper(),
        "total_utilisateurs": len(users_with_role),
        "nb_consultations_total": stats_role.aggregate(Sum("nb_consultations"))["nb_consultations__sum"] or 0,
        "nb_consultations_ce_mois": stats_role.aggregate(Sum("nb_consultations_ce_mois"))["nb_consultations_ce_mois__sum"] or 0,
        "nb_rdv_total": stats_role.aggregate(Sum("nb_rdv"))["nb_rdv__sum"] or 0,
        "nb_rdv_ce_mois": stats_role.aggregate(Sum("nb_rdv_ce_mois"))["nb_rdv_ce_mois__sum"] or 0,
        "nb_prescriptions_total": stats_role.aggregate(Sum("nb_prescriptions"))["nb_prescriptions__sum"] or 0,
        "nb_prescriptions_ce_mois": stats_role.aggregate(Sum("nb_prescriptions_ce_mois"))["nb_prescriptions_ce_mois__sum"] or 0,
        "nb_hospitalisations_actives": stats_role.aggregate(Sum("nb_hospitalisations_actives"))["nb_hospitalisations_actives__sum"] or 0,
        "total_factures": float(stats_role.aggregate(Sum("total_factures"))["total_factures__sum"] or 0),
        "total_factures_ce_mois": float(stats_role.aggregate(Sum("total_factures_ce_mois"))["total_factures_ce_mois__sum"] or 0),
    }


@router.get("/statistiques/{user_id}")
def get_statistiques_user(request, user_id: int):
    """Récupérer les statistiques d'un utilisateur"""
    user, st, body = require_staff(request)
    if st:
        return body

    from django.shortcuts import get_object_or_404

    target_user = get_object_or_404(User, id=user_id)
    stats, created = StatistiquesUtilisateur.get_or_create(user=target_user)

    return {
        "user_id": stats.user.id,
        "username": stats.user.username,
        "nb_consultations": stats.nb_consultations,
        "nb_consultations_ce_mois": stats.nb_consultations_ce_mois,
        "nb_rdv": stats.nb_rdv,
        "nb_rdv_ce_mois": stats.nb_rdv_ce_mois,
        "nb_prescriptions": stats.nb_prescriptions,
        "nb_prescriptions_ce_mois": stats.nb_prescriptions_ce_mois,
        "nb_hospitalisations": stats.nb_hospitalisations,
        "nb_hospitalisations_actives": stats.nb_hospitalisations_actives,
        "nb_examens": stats.nb_examens,
        "nb_examens_ce_mois": stats.nb_examens_ce_mois,
        "total_factures": float(stats.total_factures),
        "total_factures_ce_mois": float(stats.total_factures_ce_mois),
        "derniere_activite": stats.derniere_activite.isoformat(),
        "metriques_personnalisees": stats.metriques_personnalisees,
    }


@router.post("/statistiques/{user_id}/reset-mensuel")
def reset_statistiques_mensuelles(request, user_id: int):
    """Réinitialiser les compteurs mensuels"""
    user, st, body = require_staff(request)
    if st:
        return body

    from django.shortcuts import get_object_or_404

    target_user = get_object_or_404(User, id=user_id)
    stats = get_object_or_404(StatistiquesUtilisateur, user=target_user)
    stats.reset_mensuel()

    return {"success": True, "message": "Compteurs mensuels réinitialisés"}