import json
import logging
from django.utils.deprecation import MiddlewareMixin
from django.conf import settings
from django.utils import timezone
from django.contrib.auth import get_user_model

from clinical.models import AuditLog

logger = logging.getLogger(__name__)

# Champs jamais journalisés en clair dans l'audit (mots de passe, codes, secrets).
SENSITIVE_FIELDS = {
    'password', 'mot_de_passe', 'new_password', 'old_password',
    'code', 'mfa_code', 'code_confirmation', 'code_mfa',
    'token', 'access_token', 'refresh_token',
    'secret', 'fernet_key', 'jwt_secret',
}
REDACTED = '***REDACTED***'

# ✅ Chemins à NE PAS auditer (statiques, healthcheck, etc.)
AUDIT_SKIP_PATHS = {
    '/static/',
    '/media/',
    '/api/v1/health',
    '/.well-known/',
}


def _redact(value):
    """Masque récursivement les champs sensibles d'un dict/list avant audit."""
    if isinstance(value, dict):
        return {
            k: (REDACTED if k.lower() in SENSITIVE_FIELDS else _redact(v))
            for k, v in value.items()
        }
    if isinstance(value, list):
        return [_redact(v) for v in value]
    return value


class AuditMiddleware(MiddlewareMixin):
    """Middleware qui enregistre chaque requête HTTP comme une entrée d'audit."""

    def process_response(self, request, response):
        try:
            # ✅ Ne pas auditer les assets statiques ni les healthchecks
            if any(request.path.startswith(skip) for skip in AUDIT_SKIP_PATHS):
                return response

            user = None
            role = ''
            if hasattr(request, 'user') and request.user.is_authenticated:
                user = request.user
                role = getattr(getattr(request.user, 'role', None), 'role', '')

            body = None
            if request.method in ('POST', 'PUT', 'PATCH', 'DELETE'):
                try:
                    body = json.loads(request.body.decode('utf-8')) if request.body else {}
                except Exception:
                    body = request.POST.dict() if hasattr(request, 'POST') else {}
            else:
                body = {}

            query_params = request.GET.dict() if request.GET else {}
            ip_address = request.META.get('REMOTE_ADDR', '')
            user_agent = request.META.get('HTTP_USER_AGENT', '')

            # ✅ Vérifier que le modèle AuditLog existe avant d'écrire
            try:
                AuditLog.objects.create(
                    user=user,
                    role=role,
                    action=f"{request.method} {request.path}",
                    path=request.path,
                    method=request.method,
                    object_type='',
                    object_id='',
                    message='Audit request logged',
                    data={
                        'query_params': _redact(query_params),
                        'body': _redact(body),
                    },
                    ip_address=ip_address,
                    user_agent=user_agent,
                    status_code=getattr(response, 'status_code', None),
                )
            except Exception as e:
                # Le modèle n'existe peut-être pas encore (migrations non appliquées)
                logger.debug('AuditLog non disponible: %s', e)
        except Exception:
            # Un échec d'audit ne doit jamais casser la requête utilisateur,
            # mais il ne doit pas non plus disparaître sans laisser de trace :
            # journal de conformité incomplet = problème à surveiller.
            logger.exception('AuditMiddleware: échec de l\'écriture du journal d\'audit pour %s %s', request.method, request.path)

        return response
