"""Mot de passe oublié — patient (email) / staff (demande admin)."""
import secrets

from django.conf import settings as djsettings
from django.contrib.auth import authenticate
from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from django.utils import timezone
from datetime import timedelta

from ninja import Router, Schema

from clinical.extended_models import PasswordResetRequest, PatientPasswordResetToken, UserLoginMeta
from clinical.models import Role
from sghi.api_auth import get_user_role
from sghi.security import send_templated_email

router = Router(tags=['Mot de passe'])


class ForgotPasswordIn(Schema):
    username: str


class ResetPasswordIn(Schema):
    token: str
    new_password: str


class StaffLoginIn(Schema):
    username: str
    password: str


def _find_user(username: str):
    u = username.strip().lower()
    return User.objects.filter(username__iexact=u).first() or User.objects.filter(email__iexact=u).first()


@router.post('/forgot-password', auth=None)
def forgot_password(request, payload: ForgotPasswordIn):
    user = _find_user(payload.username)
    if not user:
        return {'success': True, 'message': 'Si le compte existe, une procédure a été lancée.'}
    role = get_user_role(user)
    if role == 'PATIENT':
        token = secrets.token_urlsafe(32)
        PatientPasswordResetToken.objects.create(
            user=user,
            token=token,
            expires_at=timezone.now() + timedelta(hours=2),
        )
        front = getattr(djsettings, 'FRONTEND_URL', 'http://localhost:5173').rstrip('/')
        link = f'{front}/reset-password?token={token}'
        if user.email:
            try:
                from sghi.document_branding import email_branding_context
                send_templated_email(
                    'Réinitialisation mot de passe — SGHI',
                    user.email,
                    'emails/password_reset.html',
                    email_branding_context({'link': link, 'user': user}),
                )
            except Exception:
                if djsettings.DEBUG:
                    print(f'[SGHI RESET] {user.email} → {link}')
        return {'success': True, 'message': 'Un lien de réinitialisation a été envoyé par email.', 'kind': 'patient'}
    PasswordResetRequest.objects.create(
        user=user,
        kind='staff',
        status='pending',
        message=f'Demande depuis le portail staff ({user.username})',
    )
    return {
        'success': True,
        'message': 'Demande transmise à l\'administrateur. Il vous communiquera vos identifiants après validation.',
        'kind': 'staff',
    }


@router.post('/reset-password', auth=None)
def reset_password_patient(request, payload: ResetPasswordIn):
    row = PatientPasswordResetToken.objects.filter(
        token=payload.token, used=False, expires_at__gt=timezone.now(),
    ).select_related('user').first()
    if not row:
        return 400, {'success': False, 'error': 'Lien invalide ou expiré'}
    pwd = payload.new_password.strip()
    if len(pwd) < 6:
        return 400, {'success': False, 'error': 'Mot de passe trop court'}
    user = row.user
    user.set_password(pwd)
    user.save()
    row.used = True
    row.save()
    # Mot de passe choisi par le patient lui-même : on n'a plus besoin de le
    # lui ré-afficher (contrairement à un mot de passe généré par un admin),
    # donc on ne le stocke pas en clair. On efface aussi toute trace d'un
    # ancien mot de passe en clair (ex: créé par un admin avant ce reset).
    meta = getattr(user, 'login_meta', None)
    if meta:
        meta.password_visible = ''
        meta.show_credentials_popup = False
        meta.save(update_fields=['password_visible', 'show_credentials_popup'])
    return {'success': True, 'message': 'Mot de passe mis à jour — vous pouvez vous connecter.'}


@router.post('/ack-credentials-popup')
def ack_credentials_popup(request):
    from sghi.api_auth import get_request_user
    user = get_request_user(request)
    if not user:
        return 401, {'success': False}
    meta = getattr(user, 'login_meta', None)
    if meta:
        # L'utilisateur a vu son mot de passe : on l'efface de la base,
        # on n'en a plus besoin (il ne doit pas rester en clair indéfiniment).
        meta.password_visible = ''
        meta.show_credentials_popup = False
        meta.save(update_fields=['password_visible', 'show_credentials_popup'])
    return {'success': True}
