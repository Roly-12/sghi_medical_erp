from functools import wraps

from django.contrib.auth.decorators import login_required
from django.shortcuts import redirect
from django.conf import settings

STAFF_ROLES = frozenset({
    'SUPER_ADMIN', 'ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
    'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE',
})


def staff_required(view_func):
    """Accès réservé au personnel — interface /manage/."""
    @login_required(login_url='/manage/login/')
    @wraps(view_func)
    def _wrapped(request, *args, **kwargs):
        if request.user.is_superuser:
            return view_func(request, *args, **kwargs)
        role = getattr(getattr(request.user, 'role', None), 'role', None)
        if role not in STAFF_ROLES:
            frontend = getattr(settings, 'FRONTEND_URL', 'http://localhost:5173')
            return redirect(f'{frontend}/login')
        return view_func(request, *args, **kwargs)
    return _wrapped
