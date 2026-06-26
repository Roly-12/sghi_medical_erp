"""Notifications email rendez-vous — design hôpital + logo."""
import logging

from django.conf import settings
from django.template.loader import render_to_string
from django.utils.html import strip_tags

from clinical.models import ParametresSite, RendezVous

logger = logging.getLogger(__name__)

ACTIONS = {
    'demande': {
        'subject': 'Demande de rendez-vous reçue',
        'titre': 'Votre demande est enregistrée',
        'intro': 'Nous avons bien reçu votre demande de rendez-vous. Notre équipe d\'accueil va la traiter sous peu.',
        'badge': 'En attente',
        'badge_color': '#d97706',
        'badge_bg': '#fef3c7',
    },
    'attente': {
        'subject': 'Rendez-vous en attente de confirmation',
        'titre': 'Rendez-vous en attente',
        'intro': 'Votre rendez-vous est en attente de validation par notre service accueil.',
        'badge': 'En attente',
        'badge_color': '#d97706',
        'badge_bg': '#fef3c7',
    },
    'confirme': {
        'subject': 'Rendez-vous confirmé',
        'titre': 'Votre rendez-vous est confirmé',
        'intro': 'Nous vous confirmons votre rendez-vous. Merci de vous présenter à l\'accueil 15 minutes avant l\'heure prévue.',
        'badge': 'Confirmé',
        'badge_color': '#15803d',
        'badge_bg': '#dcfce7',
    },
    'annule': {
        'subject': 'Rendez-vous annulé',
        'titre': 'Rendez-vous annulé',
        'intro': 'Votre rendez-vous a été annulé. Pour reprendre un créneau, connectez-vous à votre espace patient.',
        'badge': 'Annulé',
        'badge_color': '#b91c1c',
        'badge_bg': '#fee2e2',
    },
    'decale': {
        'subject': 'Rendez-vous reporté',
        'titre': 'Votre rendez-vous a été reporté',
        'intro': 'La date ou l\'heure de votre rendez-vous a été modifiée. Vous trouverez le nouveau créneau ci-dessous.',
        'badge': 'Reporté',
        'badge_color': '#0369a1',
        'badge_bg': '#e0f2fe',
    },
    'termine': {
        'subject': 'Rendez-vous terminé',
        'titre': 'Consultation terminée',
        'intro': 'Votre consultation s\'est terminée. Merci de votre confiance.',
        'badge': 'Terminé',
        'badge_color': '#475569',
        'badge_bg': '#f1f5f9',
    },
}


def _logo_src(site: ParametresSite) -> str | None:
    if site.logo_base64:
        return site.logo_base64 if site.logo_base64.startswith('data:') else f'data:image/png;base64,{site.logo_base64}'
    if site.logo:
        base = getattr(settings, 'PUBLIC_BASE_URL', 'http://127.0.0.1:8000').rstrip('/')
        return f'{base}{site.logo.url}'
    return None


def branding_context() -> dict:
    site = ParametresSite.get_instance()
    return {
        'nom_site': site.nom_site or 'SGHI Medical',
        'logo_src': _logo_src(site),
        'site_adresse': site.adresse_siege or 'Brazzaville, République du Congo',
        'site_telephone': site.telephone_contact or '',
        'site_email': site.email_contact or settings.DEFAULT_FROM_EMAIL,
        'frontend_url': getattr(settings, 'FRONTEND_URL', 'http://localhost:5173'),
    }


def _patient_email(rdv: RendezVous) -> str | None:
    return (rdv.patient.email or '').strip() or None


def notifier_rdv(rdv: RendezVous, action: str, *, ancienne_date=None) -> bool:
    """Envoie un email patient pour une action RDV."""
    from django.core.mail import send_mail

    email = _patient_email(rdv)
    if not email:
        logger.warning('RDV #%s : pas d\'email patient', rdv.id)
        return False

    meta = ACTIONS.get(action, ACTIONS['demande'])
    ctx = {
        **branding_context(),
        **meta,
        'action': action,
        'rdv': rdv,
        'patient': rdv.patient,
        'medecin': rdv.medecin,
        'medecin_nom': f"Dr {rdv.medecin.user.last_name} {rdv.medecin.user.first_name}".strip(),
        'ancienne_date': ancienne_date,
        'motif': rdv.motif or 'Consultation',
    }

    try:
        html = render_to_string('emails/rdv_notification.html', ctx)
        plain = strip_tags(html)
        send_mail(
            f"{meta['subject']} — {ctx['nom_site']}",
            plain,
            settings.DEFAULT_FROM_EMAIL,
            [email],
            html_message=html,
            fail_silently=False,
        )
        return True
    except Exception:
        logger.exception('Échec email RDV #%s action=%s', rdv.id, action)
        return False


def appliquer_action_rdv(rdv: RendezVous, action: str, *, nouvelle_date=None) -> RendezVous:
    """Met à jour le statut / date et notifie le patient."""
    ancienne = rdv.date_heure
    mail_action = action

    if action == 'confirmer':
        rdv.statut = 'CONFIRME'
        mail_action = 'confirme'
    elif action == 'annuler':
        rdv.statut = 'ANNULE'
        mail_action = 'annule'
    elif action == 'attente':
        rdv.statut = 'DEMANDE'
        mail_action = 'attente'
    elif action == 'terminer':
        rdv.statut = 'TERMINE'
        mail_action = 'termine'
    elif action == 'decaler':
        if not nouvelle_date:
            raise ValueError('date_heure requise pour décaler')
        rdv.date_heure = nouvelle_date
        mail_action = 'decale'
    else:
        raise ValueError(f'Action inconnue: {action}')

    rdv.save()
    ancienne_mail = ancienne if mail_action == 'decale' else None
    from django.conf import settings as djsettings
    if getattr(djsettings, 'CELERY_BROKER_URL', None):
        try:
            from clinical.tasks import send_rdv_notification
            send_rdv_notification.delay(
                rdv.id,
                mail_action,
                ancienne_mail.isoformat() if ancienne_mail else None,
            )
        except Exception:
            logger.exception('Celery RDV notification — repli synchrone')
            notifier_rdv(rdv, mail_action, ancienne_date=ancienne_mail)
    else:
        notifier_rdv(rdv, mail_action, ancienne_date=ancienne_mail)
    return rdv
