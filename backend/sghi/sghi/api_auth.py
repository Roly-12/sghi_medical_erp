"""Authentification unifiée session Django + JWT Bearer pour Django Ninja."""
import logging

from django.contrib.auth.models import User

from .jwt_auth import decode_token

logger = logging.getLogger(__name__)


def get_request_user(request):
    """Retourne l'utilisateur authentifié (session ou JWT)."""
    if getattr(request, 'user', None) and request.user.is_authenticated:
        return request.user

    auth_header = request.META.get('HTTP_AUTHORIZATION', '')
    if auth_header.startswith('Bearer '):
        token = auth_header[7:]
        try:
            payload = decode_token(token)
            if payload.get('type') == 'access':
                return User.objects.get(id=payload['user_id'])
        except User.DoesNotExist:
            logger.warning('JWT valide mais user_id introuvable (utilisateur supprimé ?)')
        except Exception as e:
            # On ne révèle jamais à l'appelant pourquoi l'auth a échoué (token expiré,
            # signature invalide, malformé...) — mais on le journalise pour pouvoir
            # diagnostiquer un problème systémique (ex: mauvaise clé de signature).
            logger.warning('Échec décodage JWT Bearer : %s: %s', type(e).__name__, e)
    return None


def get_user_role(user) -> str | None:
    if user and hasattr(user, 'role'):
        return user.role.role
    return None


def user_has_permission(user, permission: str) -> bool:
    if not user:
        return False
    if user.is_superuser:
        return True
    if hasattr(user, 'role'):
        return user.role.has_permission(permission)
    return False


def require_auth(request):
    user = get_request_user(request)
    if not user:
        return None, 401, {'success': False, 'error': 'Authentification requise'}
    return user, None, None


def require_roles(request, *roles):
    user, status, body = require_auth(request)
    if status:
        return None, status, body
    role = get_user_role(user)
    if role not in roles and not user.is_superuser:
        return None, 403, {'success': False, 'error': 'Accès non autorisé pour ce rôle'}
    return user, None, None


def require_staff(request):
    """Personnel hospitalier (tous rôles sauf PATIENT)."""
    user, status, body = require_auth(request)
    if status:
        return None, status, body
    if user.is_superuser:
        return user, None, None
    role = get_user_role(user)
    staff = {
        'SUPER_ADMIN', 'ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
        'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE',
    }
    if role not in staff:
        return None, 403, {'success': False, 'error': 'Accès réservé au personnel'}
    return user, None, None


STAFF_ROLES = frozenset({
    'SUPER_ADMIN', 'ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
    'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE',
})


def get_client_ip(request) -> str:
    forwarded = request.META.get('HTTP_X_FORWARDED_FOR', '')
    if forwarded:
        return forwarded.split(',')[0].strip()
    return request.META.get('REMOTE_ADDR', '')


def get_patient_profile(user):
    return getattr(user, 'patient_profile', None) if user else None


def require_patient_self_or_staff(request, patient_id: int):
    """Staff ou patient accédant à son propre dossier."""
    user, status, body = require_auth(request)
    if status:
        return None, status, body
    if user.is_superuser:
        return user, None, None
    role = get_user_role(user)
    if role in STAFF_ROLES:
        return user, None, None
    profile = get_patient_profile(user)
    if role == 'PATIENT' and profile and profile.id == patient_id:
        return user, None, None
    return None, 403, {'success': False, 'error': 'Accès refusé à ce dossier patient'}


def audit_entity_change(user, action: str, object_type: str, object_id, old_value=None, new_value=None, request=None):
    """Audit métier avec old/new values (CdC §5)."""
    from clinical.services import audit_metier
    ip = get_client_ip(request) if request else ''
    audit_metier(user, action, object_type, object_id, old_value, new_value, ip)
