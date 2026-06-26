"""Garde-fous auth pour les routers métier."""
from sghi.api_auth import (
    require_auth,
    require_staff,
    require_roles,
    require_patient_self_or_staff,
    get_user_role,
    get_patient_profile,
    STAFF_ROLES,
)


def guard_staff(request):
    return require_staff(request)


def guard_billing(request):
    return require_roles(
        request, 'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN', 'COMPTABLE',
    )


def guard_billing_manage(request):
    """Création / gestion des factures (hors enregistrement paiement espèces)."""
    return require_roles(request, 'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN')


def guard_comptable(request):
    return require_roles(request, 'ADMIN', 'SUPER_ADMIN', 'COMPTABLE')


def guard_lab_staff(request):
    return require_roles(
        request, 'ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'LABORANTIN', 'BIOLOGISTE',
    )


def guard_rh(request):
    return require_roles(request, 'ADMIN', 'SUPER_ADMIN')


def guard_prescription_staff(request):
    return require_roles(request, 'ADMIN', 'SUPER_ADMIN', 'MEDECIN')


def guard_patient_or_lab_staff(request, patient_id: int):
    user, status, body = require_auth(request)
    if status:
        return None, status, body
    role = get_user_role(user)
    if role in STAFF_ROLES or user.is_superuser:
        return user, None, None
    profile = get_patient_profile(user)
    if role == 'PATIENT' and profile and profile.id == patient_id:
        return user, None, None
    return None, 403, {'success': False, 'error': 'Accès refusé'}
