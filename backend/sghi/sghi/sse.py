"""Flux d'événements temps réel (Server-Sent Events).

Compromis volontaire entre polling client et WebSocket complet (Channels) :
le serveur garde la connexion HTTP ouverte et vérifie en interne, à intervalle
court, s'il y a du nouveau pour CET utilisateur précisément (flux par
utilisateur, pas un flux global filtré côté client). Pas de dépendance
supplémentaire (pas de Channels/Redis pub-sub requis) — adapté à l'échelle
d'un seul hôpital.

Émet trois types d'événements :
  - "message"      : nouveau message dans une conversation médicale de l'utilisateur
  - "rdv"          : un de ses rendez-vous a été créé ou a changé de statut
  - "notification" : (staff uniquement) alertes opérationnelles (stock, lits, examens)

Le client se reconnecte automatiquement (comportement natif d'EventSource) si la
connexion tombe — chaque tick est donc sans état côté serveur au-delà de la requête.
"""
from __future__ import annotations

import json
import time
import logging

from django.contrib.auth.models import User
from django.http import StreamingHttpResponse
from django.utils import timezone

from sghi.jwt_auth import decode_token
from sghi.api_auth import get_user_role

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS = 3
HEARTBEAT_EVERY_TICKS = 10  # heartbeat toutes les ~30s pour garder la connexion vivante
MAX_STREAM_SECONDS = 60 * 20  # le client se reconnecte après 20 min (évite les connexions zombies)


def _authenticate_sse(request):
    """Auth dédiée SSE : cookie de session (cas web normal) ou ?token=... en
    query param, car l'API EventSource native du navigateur ne permet pas
    d'envoyer de header Authorization personnalisé."""
    if getattr(request, 'user', None) and request.user.is_authenticated:
        return request.user

    token = request.GET.get('token', '')
    if token:
        try:
            payload = decode_token(token)
            if payload.get('type') == 'access':
                return User.objects.filter(id=payload['user_id']).first()
        except Exception as e:
            logger.warning('SSE: échec auth par token query param: %s: %s', type(e).__name__, e)
    return None


def _format_sse(event: str, data: dict) -> str:
    payload = json.dumps(data, default=str, ensure_ascii=False)
    return f"event: {event}\ndata: {payload}\n\n"


def _new_messages_for(user, since_id: int):
    """Nouveaux messages dans les conversations de l'utilisateur (patient ou médecin),
    en excluant ses propres messages (il les a déjà vus en les envoyant)."""
    from clinical.extended_models import MessageMedical

    qs = MessageMedical.objects.filter(id__gt=since_id).exclude(auteur=user).select_related(
        'conversation', 'conversation__patient', 'conversation__medecin', 'auteur'
    )
    role = get_user_role(user)
    if role == 'PATIENT':
        profile = getattr(user, 'patient_profile', None)
        if not profile:
            return []
        qs = qs.filter(conversation__patient=profile)
    elif hasattr(user, 'medecin_profile'):
        qs = qs.filter(conversation__medecin=user.medecin_profile)
    else:
        return []
    return list(qs.order_by('id')[:50])


def _rdv_changes_for(user, since_dt):
    """RDV créés ou modifiés (changement de statut) depuis le dernier tick,
    concernant cet utilisateur (patient propriétaire, médecin concerné, ou
    tout le staff secrétariat/admin)."""
    from clinical.models import RendezVous

    qs = RendezVous.objects.filter(updated_at__gt=since_dt).select_related('patient', 'medecin', 'medecin__user')
    role = get_user_role(user)
    if role == 'PATIENT':
        profile = getattr(user, 'patient_profile', None)
        if not profile:
            return []
        qs = qs.filter(patient=profile)
    elif role == 'MEDECIN' and hasattr(user, 'medecin_profile'):
        qs = qs.filter(medecin=user.medecin_profile)
    elif role in ('SECRETAIRE', 'ADMIN', 'SUPER_ADMIN') or user.is_superuser:
        pass  # voit tous les RDV
    else:
        return []
    return list(qs.order_by('updated_at')[:50])


def _staff_notifications_for(user):
    """Réutilise le même calcul que GET /notifications (alertes opérationnelles),
    uniquement pour le personnel hospitalier."""
    role = get_user_role(user)
    staff_roles = {
        'SUPER_ADMIN', 'ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
        'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE',
    }
    if role not in staff_roles and not user.is_superuser:
        return []
    from sghi.api import _compute_notifications  # réutilise la logique existante
    return _compute_notifications()


def sse_stream(request):
    user = _authenticate_sse(request)
    if not user:
        resp = StreamingHttpResponse(
            _format_sse('error', {'message': 'Authentification requise'}),
            content_type='text/event-stream',
            status=401,
        )
        origin = request.META.get('HTTP_ORIGIN', '')
        if origin:
            resp['Access-Control-Allow-Origin'] = origin
            resp['Vary'] = 'Origin'
        return resp

    def event_generator():
        last_message_id = 0
        last_rdv_check = timezone.now()
        last_notifs_hash = None
        tick = 0
        started = time.monotonic()

        yield _format_sse('ready', {'message': 'Connexion établie'})

        while time.monotonic() - started < MAX_STREAM_SECONDS:
            tick += 1
            now = timezone.now()

            try:
                new_messages = _new_messages_for(user, last_message_id)
                for m in new_messages:
                    last_message_id = max(last_message_id, m.id)
                    yield _format_sse('message', {
                        'id': m.id,
                        'conversation_id': m.conversation_id,
                        'auteur': m.auteur.get_full_name() or m.auteur.username,
                        'contenu': m.contenu[:200],
                        'created_at': m.created_at.isoformat(),
                    })
            except Exception:
                logger.exception('SSE: erreur lors de la vérification des messages (user=%s)', user.id)

            try:
                rdv_changes = _rdv_changes_for(user, last_rdv_check)
                for r in rdv_changes:
                    yield _format_sse('rdv', {
                        'id': r.id,
                        'patient_id': r.patient_id,
                        'medecin': f"{r.medecin.user.first_name} {r.medecin.user.last_name}".strip(),
                        'date_heure': r.date_heure.isoformat(),
                        'statut': r.statut,
                    })
                last_rdv_check = now
            except Exception:
                logger.exception('SSE: erreur lors de la vérification des RDV (user=%s)', user.id)

            try:
                notifs = _staff_notifications_for(user)
                notifs_hash = json.dumps(notifs, sort_keys=True, default=str)
                if notifs_hash != last_notifs_hash:
                    last_notifs_hash = notifs_hash
                    yield _format_sse('notification', {'items': notifs})
            except Exception:
                logger.exception('SSE: erreur lors du calcul des notifications (user=%s)', user.id)

            if tick % HEARTBEAT_EVERY_TICKS == 0:
                yield _format_sse('heartbeat', {'time': now.isoformat()})

            time.sleep(POLL_INTERVAL_SECONDS)

        yield _format_sse('reconnect', {'message': 'Reconnexion nécessaire'})

    response = StreamingHttpResponse(event_generator(), content_type='text/event-stream')
    response['Cache-Control'] = 'no-cache'
    response['X-Accel-Buffering'] = 'no'  # désactive le buffering nginx pour un vrai streaming
    origin = request.META.get('HTTP_ORIGIN', '')
    if origin:
        response['Access-Control-Allow-Origin'] = origin
        response['Vary'] = 'Origin'
    return response
