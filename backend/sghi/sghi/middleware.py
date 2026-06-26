import json
from django.utils.deprecation import MiddlewareMixin
from django.conf import settings
from django.utils import timezone
from django.contrib.auth import get_user_model

from clinical.models import AuditLog


class AuditMiddleware(MiddlewareMixin):
    """Middleware qui enregistre chaque requête HTTP comme une entrée d'audit."""

    def process_response(self, request, response):
        try:
            if request.path.startswith(settings.STATIC_URL) or request.path.startswith(settings.MEDIA_URL):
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
                    'query_params': query_params,
                    'body': body,
                },
                ip_address=ip_address,
                user_agent=user_agent,
                status_code=getattr(response, 'status_code', None),
            )
        except Exception:
            pass

        return response
