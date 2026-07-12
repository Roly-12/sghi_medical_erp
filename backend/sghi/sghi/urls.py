from django.urls import path, re_path, include
from django.conf import settings
from django.conf.urls.static import static
from django.http import HttpResponse
from django.shortcuts import redirect
from django.views.static import serve
from .api import api
from .sse import sse_stream
from .views import handler404, handler500


def redirect_legacy_api(request, path=''):
    """Anciennes URLs /api/* → /api/v1/* (sans dupliquer le routeur Ninja)."""
    qs = request.META.get('QUERY_STRING', '')
    url = f'/api/v1/{path}'
    if qs:
        url += f'?{qs}'
    return redirect(url, permanent=False)

FRONTEND = getattr(settings, 'FRONTEND_URL', 'http://localhost:5173').rstrip('/')


def api_home(request):
    return redirect(f"{FRONTEND}/accueil")


urlpatterns = [
    path('', api_home),
    path('manage/', include('clinical.manage_urls')),
    path('api/v1/events/stream', sse_stream),
    path('api/v1/', api.urls),
    re_path(r'^api/(?!v1(?:/|$))(?P<path>.*)$', redirect_legacy_api),
    re_path(r'^media/(?P<path>.*)$', serve, {'document_root': settings.MEDIA_ROOT}),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)

handler404 = 'sghi.views.handler404'
handler500 = 'sghi.views.handler500'
