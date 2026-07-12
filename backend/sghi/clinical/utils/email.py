from django.core.mail import send_mail
from django.conf import settings
from django.template.loader import render_to_string
from django.utils.html import strip_tags

from sghi.document_branding import email_branding_context


def envoyer_notification_patient(email, sujet, message, lien=None):
    """Envoie une notification par email au patient"""
    try:
        context = email_branding_context({
            'sujet': sujet,
            'subject': sujet,
            'message': message,
            'lien': lien,
            'titre': sujet,
            'intro': message,
        })
        
        html_message = render_to_string('emails/generic_notification.html', context)
        plain_message = strip_tags(html_message)
        
        send_mail(
            sujet,
            plain_message,
            settings.DEFAULT_FROM_EMAIL,
            [email],
            html_message=html_message,
            fail_silently=False,
        )
        return True
    except Exception as e:
        print(f"Erreur envoi email: {e}")
        return False


def send_template_email(to, subject, template, context):
    try:
        ctx = email_branding_context(context or {})
        html_message = render_to_string(template, ctx)
        plain_message = strip_tags(html_message)
        send_mail(subject, plain_message, settings.DEFAULT_FROM_EMAIL, [to], html_message=html_message)
        return True
    except Exception as e:
        print(f"Erreur envoi email: {e}")
        return False


def envoyer_code_mfa(email, code):
    """Envoie le code MFA avec branding site"""
    try:
        context = email_branding_context({
            'subject': 'Code d\'authentification',
            'titre': 'Votre code de connexion',
            'intro': 'Utilisez ce code pour finaliser votre connexion sécurisée.',
            'code': code,
            'validite': '5 minutes',
        })
        html_message = render_to_string('emails/mfa_code.html', context)
        plain_message = f"Code SGHI : {code}\nValable 5 minutes.\n{context['nom_site']}"
        send_mail(
            f"{context['nom_site']} — Code de connexion",
            plain_message,
            settings.DEFAULT_FROM_EMAIL,
            [email],
            html_message=html_message,
            fail_silently=False,
        )
        return True
    except Exception as e:
        print(f"Erreur envoi email: {e}")
        return False
