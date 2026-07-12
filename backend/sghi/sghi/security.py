# backend/sghi/sghi/security.py
import hashlib
import logging
import random
import base64
from cryptography.fernet import Fernet
from django.conf import settings
from django.core.mail import send_mail
from datetime import datetime, timedelta

from django.utils import timezone as dj_timezone

logger = logging.getLogger(__name__)

# Générer une clé Fernet valide (32 bytes encodés en base64)
def get_cipher_key():
    """Récupère ou génère une clé de chiffrement valide"""
    if hasattr(settings, 'FERNET_KEY') and settings.FERNET_KEY:
        key = settings.FERNET_KEY
        # Vérifier si la clé est valide, sinon en générer une
        try:
            Fernet(key.encode())
            return key.encode()
        except Exception:
            logger.error(
                'FERNET_KEY configurée est invalide — une nouvelle clé temporaire va être '
                'générée. ATTENTION : tout ID déjà chiffré avec l\'ancienne clé deviendra '
                'indéchiffrable après ce redémarrage.'
            )

    # Générer une clé valide
    return Fernet.generate_key()

# Initialiser Fernet
cipher = Fernet(get_cipher_key())

def chiffrer_id(valeur):
    """Chiffre un ID (entier) en string"""
    if valeur is None:
        return None
    return cipher.encrypt(str(valeur).encode()).decode()

def dechiffrer_id(valeur_chiffree):
    """Déchiffre un ID chiffré en entier"""
    if valeur_chiffree is None:
        return None
    return int(cipher.decrypt(valeur_chiffree.encode()).decode())

# Stockage temporaire des codes MFA (legacy — préférer mfa_store)
mfa_codes = {}

def normalize_email_local(email):
    return (email or '').strip().lower()

def generer_code_mfa():
    return str(random.randint(100000, 999999))

def envoyer_code_mfa(email, code):
    """Envoie le code MFA. En DEBUG sans SMTP, enregistre le code et log en console."""
    from sghi.email_delivery import email_is_configured, send_transactional_email

    expires = dj_timezone.now() + timedelta(minutes=5)
    email_norm = normalize_email_local(email)

    def _persist():
        from sghi.mfa_store import store_mfa_code
        store_mfa_code(email, code)
        # store_mfa_code / store_pending_login synchronisent déjà mfa_codes
        if email_norm not in mfa_codes:
            mfa_codes[email_norm] = {'code': str(code).strip(), 'expires_at': expires}

    if not email_is_configured():
        logger.error('Email non configuré (BREVO_API_KEY ou EMAIL_HOST_PASSWORD requis)')
        if settings.DEBUG:
            _persist()
            logger.warning('DEBUG MFA (sans email) pour %s : %s', email, code)
            print(f'[SGHI MFA] {email} → code: {code}')
            return True
        return False

    site_name = getattr(settings, 'SITE_NAME', 'SGHI Medical ERP')
    try:
        from django.template.loader import render_to_string
        from sghi.document_branding import email_branding_context

        subject = f'Vérification de connexion — {site_name}'
        context = email_branding_context({
            'subject': subject,
            'titre': 'Code de connexion sécurisé',
            'intro': 'Utilisez ce code pour finaliser votre connexion. Il est personnel et confidentiel.',
            'code': code,
            'validite': '5 minutes',
            'badge': 'Authentification',
            'badge_color': '#0d5c52',
            'badge_bg': '#dff3ef',
        })
        html_message = render_to_string('emails/mfa_code.html', context)
        plain_message = (
            f'Bonjour,\n\n'
            f'Votre code de connexion {site_name} : {code}\n'
            f'Valable 5 minutes.\n\n'
            f'Si vous n\'êtes pas à l\'origine de cette demande, ignorez cet email.'
        )
        if send_transactional_email(
            to_email=email,
            subject=subject,
            plain_message=plain_message,
            html_message=html_message,
        ):
            _persist()
            return True
        raise RuntimeError('Envoi email MFA échoué (Brevo/SMTP)')
    except Exception as e:
        logger.exception('Erreur envoi email MFA vers %s: %s', email, e)
        if settings.DEBUG:
            _persist()
            logger.warning('DEBUG MFA (échec SMTP) pour %s : %s', email, code)
            print(f'[SGHI MFA] {email} → code: {code} (SMTP: {e})')
            return True
        return False

def verifier_code_mfa(email, code):
    """Secours si le cache Django a été vidé (reload serveur)."""
    email_norm = normalize_email_local(email)
    submitted = str(code or '').strip()
    if email_norm not in mfa_codes:
        return False
    stored = mfa_codes[email_norm]
    exp = stored['expires_at']
    if dj_timezone.is_naive(exp):
        exp = dj_timezone.make_aware(exp, dj_timezone.get_current_timezone())
    if dj_timezone.now() > exp:
        del mfa_codes[email_norm]
        return False
    if str(stored['code']).strip() == submitted:
        del mfa_codes[email_norm]
        return True
    return False


def send_templated_email(subject, recipient, template_name, context, html_message=None):
    """Envoie un email en utilisant un template HTML."""
    from django.template.loader import render_to_string

    context = {**context, 'subject': subject}
    if html_message is None:
        html_message = render_to_string(template_name, context)

    try:
        send_mail(
            subject,
            html_message,
            settings.DEFAULT_FROM_EMAIL,
            [recipient],
            fail_silently=False,
            html_message=html_message,
        )
        return True
    except Exception as e:
        print(f"Erreur envoi email template: {e}")
        return False


def envoyer_notification_patient(email, sujet, message, lien=None):
    context = {
        'message': message,
        'lien': lien,
        'signature': 'SGHI Medical ERP',
    }
    return send_templated_email(
        subject=sujet,
        recipient=email,
        template_name='emails/generic_notification.html',
        context=context,
    )

# Sessions actives
active_sessions = {}

def enregistrer_session(user_id, session_key):
    active_sessions[user_id] = session_key

def verifier_session_unique(user_id, session_key):
    if user_id in active_sessions:
        return active_sessions[user_id] == session_key
    return True

def supprimer_session(user_id):
    if user_id in active_sessions:
        del active_sessions[user_id]