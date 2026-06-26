from django.urls import path, re_path, include
from django.conf import settings
from django.conf.urls.static import static
from django.http import HttpResponse
from django.shortcuts import redirect
from .api import api


def redirect_legacy_api(request, path=''):
    """Anciennes URLs /api/* → /api/v1/* (sans dupliquer le routeur Ninja)."""
    qs = request.META.get('QUERY_STRING', '')
    url = f'/api/v1/{path}'
    if qs:
        url += f'?{qs}'
    return redirect(url, permanent=False)

FRONTEND = getattr(settings, 'FRONTEND_URL', 'http://localhost:5173').rstrip('/')


def api_home(request):
    html = f"""<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><title>SGHL — API</title>
<style>body{{font-family:system-ui;max-width:720px;margin:48px auto;padding:0 20px;color:#0b1c30}}
a{{color:#006591}}code{{background:#eff4ff;padding:2px 6px;border-radius:4px}}</style></head>
<body>
<h1>SGHL Medical ERP</h1>
<p><strong>Backend unique</strong> — API + interface de gestion CRUD.</p>
<ul>
<li><a href="/manage/login/"><strong>→ Backend Django (CRUD personnel)</strong></a> — <code>/manage/</code></li>
<li><a href="{FRONTEND}/login"><strong>→ Application publique (patients)</strong></a> — Vue.js <code>:5173</code></li>
<li><a href="/api/v1/docs">Documentation API</a> — mobile &amp; web</li>
</ul>
</body></html>"""
    return HttpResponse(html, content_type='text/html; charset=utf-8')


urlpatterns = [
    path('', api_home),
    path('manage/', include('clinical.manage_urls')),
    path('api/v1/', api.urls),
    re_path(r'^api/(?!v1(?:/|$))(?P<path>.*)$', redirect_legacy_api),
] + static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
