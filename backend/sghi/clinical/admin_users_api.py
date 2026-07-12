"""Gestion utilisateurs & mots de passe — réservé ADMIN / SUPER_ADMIN."""
import secrets
from datetime import timedelta

from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from django.utils import timezone
from ninja import Router, Schema

from clinical.models import Role, Patient, Service
from clinical.role_sync import sync_profiles_for_role, medecin_has_protected_refs, MEDECIN_BLOCK_MESSAGE
from clinical.extended_models import UserLoginMeta, PasswordResetRequest, PatientPasswordResetToken
from sghi.api_auth import require_staff, get_user_role

router = Router(tags=['Admin utilisateurs'])

STAFF_ROLES = [
    'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
    'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE',
]


def _require_admin(request):
    user, st, body = require_staff(request)
    if st:
        return None, st, body
    role = get_user_role(user)
    if role not in ('ADMIN', 'SUPER_ADMIN'):
        return None, 403, {'success': False, 'error': 'Accès administrateur requis'}
    return user, None, None


def _set_login_meta(user, password: str, show_popup: bool = False):
    meta, _ = UserLoginMeta.objects.get_or_create(user=user)
    meta.password_visible = password
    if show_popup:
        meta.show_credentials_popup = True
        meta.popup_message = (
            f"Identifiant : {user.username}\n"
            f"Mot de passe : {password}\n"
            f"Conservez ces informations en lieu sûr."
        )
    meta.save()


def _serialize_user(u: User) -> dict:
    role = get_user_role(u)
    meta = getattr(u, 'login_meta', None)
    return {
        'id': u.id,
        'username': u.username,
        'email': u.email or u.username,
        'first_name': u.first_name,
        'last_name': u.last_name,
        'role': role,
        'is_active': u.is_active,
        'password_visible': '',

        'show_credentials_popup': meta.show_credentials_popup if meta else False,

    }



class UserCreateIn(Schema):
    email: str
    password: str
    role: str
    first_name: str = ''
    last_name: str = ''
    specialite: str = 'Médecine générale'
    service_id: int | None = None
    show_popup_on_login: bool = True


class UserUpdateIn(Schema):
    email: str | None = None
    password: str | None = None
    role: str | None = None
    first_name: str | None = None
    last_name: str | None = None
    service_id: int | None = None
    is_active: bool | None = None
    show_popup_on_login: bool = False


class ResolveResetIn(Schema):
    new_password: str
    show_popup_on_login: bool = True
    reject: bool = False


@router.get('/users')
def list_users(request):
    admin, st, body = _require_admin(request)
    if st:
        return st, body
    users = User.objects.select_related('login_meta', 'role').order_by('username')
    return [_serialize_user(u) for u in users]


@router.post('/users')
def create_user(request, payload: UserCreateIn):
    admin, st, body = _require_admin(request)
    if st:
        return st, body
    email = payload.email.strip().lower()
    if not email:
        return 400, {'success': False, 'error': 'Email requis'}
    if User.objects.filter(username=email).exists():
        return 400, {'success': False, 'error': 'Cet identifiant existe déjà'}
    role_code = payload.role.upper()
    if role_code not in [r[0] for r in Role.ROLE_CHOICES]:
        return 400, {'success': False, 'error': 'Rôle invalide'}

    user = User.objects.create_user(
        username=email,
        email=email,
        password=payload.password,
        first_name=payload.first_name or '',
        last_name=payload.last_name or '',
        is_staff=role_code != 'PATIENT',
    )
    role_kwargs = {'role': role_code}
    if payload.service_id is not None:
        if not Service.objects.filter(id=payload.service_id).exists():
            return 400, {'success': False, 'error': 'Service introuvable'}
        role_kwargs['service_id'] = payload.service_id
    Role.objects.update_or_create(user=user, defaults=role_kwargs)
    sync_profiles_for_role(user, role_code, specialite=payload.specialite)
    _set_login_meta(user, payload.password, show_popup=payload.show_popup_on_login)
    return {'success': True, 'user': _serialize_user(user)}


@router.patch('/users/{user_id}')
def update_user(request, user_id: int, payload: UserUpdateIn):
    admin, st, body = _require_admin(request)
    if st:
        return st, body
    target = get_object_or_404(User, id=user_id)
    if target.id == admin.id and payload.is_active is False:
        return 400, {'success': False, 'error': 'Vous ne pouvez pas désactiver votre propre compte'}

    if payload.email:
        email = payload.email.strip().lower()
        if User.objects.filter(username=email).exclude(id=target.id).exists():
            return 400, {'success': False, 'error': 'Email déjà utilisé'}
        target.username = email
        target.email = email
    if payload.first_name is not None:
        target.first_name = payload.first_name
    if payload.last_name is not None:
        target.last_name = payload.last_name
    if payload.is_active is not None:
        target.is_active = payload.is_active
    if payload.password:
        target.set_password(payload.password)
        _set_login_meta(target, payload.password, show_popup=payload.show_popup_on_login)
    target.save()

    if payload.role:
        role_code = payload.role.upper()
        role_kwargs = {'role': role_code}
        if payload.service_id is not None:
            if not Service.objects.filter(id=payload.service_id).exists():
                return 400, {'success': False, 'error': 'Service introuvable'}
            role_kwargs['service_id'] = payload.service_id
        current_role = getattr(getattr(target, 'role', None), 'role', None)
        if current_role == 'MEDECIN' and role_code != 'MEDECIN':
            medecin = getattr(target, 'medecin_profile', None)
            if medecin and medecin_has_protected_refs(medecin):
                return 400, {'success': False, 'error': MEDECIN_BLOCK_MESSAGE}
        Role.objects.update_or_create(user=target, defaults=role_kwargs)
        sync_err = sync_profiles_for_role(target, role_code, specialite=payload.specialite or 'Médecine générale')
        if sync_err:
            return 400, {'success': False, 'error': sync_err}

    elif payload.service_id is not None:
        role_obj, _ = Role.objects.get_or_create(user=target)
        if not Service.objects.filter(id=payload.service_id).exists():
            return 400, {'success': False, 'error': 'Service introuvable'}
        role_obj.service_id = payload.service_id
        role_obj.save(update_fields=['service_id'])

    return {'success': True, 'user': _serialize_user(target)}


@router.delete('/users/{user_id}')
def delete_user(request, user_id: int):
    admin, st, body = _require_admin(request)
    if st:
        return st, body
    if admin.id == user_id:
        return 400, {'success': False, 'error': 'Impossible de supprimer votre propre compte'}
    from django.db.models.deletion import ProtectedError
    from clinical.models import Hospitalisation, RendezVous

    target = get_object_or_404(User, id=user_id)
    medecin = getattr(target, 'medecin_profile', None)
    if medecin and medecin_has_protected_refs(medecin):
        target.is_active = False
        target.save(update_fields=['is_active'])
        return {
            'success': False,
            'error': (
                f'Compte désactivé : {target.username} a des hospitalisations ou rendez-vous actifs. '
                'Suppression impossible tant que ces dossiers existent.'
            ),
        }
    try:
        target.delete()
    except ProtectedError:
        target.is_active = False
        target.save(update_fields=['is_active'])
        return {
            'success': False,
            'error': 'Compte désactivé : des données médicales sont encore liées à cet utilisateur.',
        }
    return {'success': True}


@router.get('/password-requests')
def list_password_requests(request, status: str = 'pending'):
    _, st, body = _require_admin(request)
    if st:
        return st, body
    qs = PasswordResetRequest.objects.select_related('user', 'processed_by')
    if status:
        qs = qs.filter(status=status)
    return [{
        'id': r.id,
        'username': r.user.username,
        'kind': r.kind,
        'status': r.status,
        'message': r.message,
        'created_at': r.created_at.isoformat(),
        'new_password_hint': r.new_password_hint,
    } for r in qs[:100]]


@router.post('/password-requests/{request_id}/resolve')
def resolve_password_request(request, request_id: int, payload: ResolveResetIn):
    admin, st, body = _require_admin(request)
    if st:
        return st, body
    req = get_object_or_404(PasswordResetRequest, id=request_id, status='pending')
    if payload.reject:
        req.status = 'rejected'
        req.processed_at = timezone.now()
        req.processed_by = admin
        req.save()
        return {'success': True}

    pwd = payload.new_password.strip()
    if len(pwd) < 6:
        return 400, {'success': False, 'error': 'Mot de passe trop court (min. 6 caractères)'}
    user = req.user
    user.set_password(pwd)
    user.save()
    _set_login_meta(user, pwd, show_popup=payload.show_popup_on_login)
    req.status = 'done'
    req.processed_at = timezone.now()
    req.processed_by = admin
    req.new_password_hint = pwd
    req.save()
    return {'success': True, 'user': _serialize_user(user)}
