from django.core.mail import send_mail
from django.conf import settings
from django.template.loader import render_to_string
from django.utils.html import strip_tags

def envoyer_notification_patient(email, sujet, message, lien=None):
    """Envoie une notification par email au patient"""
    try:
        context = {
            'sujet': sujet,
            'message': message,
            'lien': lien,
            'nom_site': getattr(settings, 'NOM_SITE', 'SGHI Medical')
        }
        
        # Version HTML avec template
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
        html_message = render_to_string(template, context)
        plain_message = strip_tags(html_message)
        send_mail(subject, plain_message, settings.DEFAULT_FROM_EMAIL, [to], html_message=html_message)
        return True
    except Exception as e:
        print(f"Erreur envoi email: {e}")
        return False


def envoyer_code_mfa(email, code):
    """Envoie le code MFA"""
    try:
        send_mail(
            'Code d\'authentification SGHI',
            f'Votre code de connexion est: {code}\n\nValable 5 minutes.',
            settings.DEFAULT_FROM_EMAIL,
            [email],
            fail_silently=False,
        )
        return True
    except Exception as e:
        print(f"Erreur envoi email: {e}")
        return False