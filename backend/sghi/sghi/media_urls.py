"""URLs médias absolues pour le frontend hébergé sur un autre domaine (Vercel)."""
from django.conf import settings


def absolute_media_url(relative_url, request=None):
    if not relative_url:
        return None
    url = str(relative_url).strip()
    if url.startswith(("http://", "https://", "data:")):
        return url
    if request is not None:
        try:
            return request.build_absolute_uri(url)
        except Exception:
            pass
    base = (
        getattr(settings, "PUBLIC_BASE_URL", "")
        or getattr(settings, "RENDER_EXTERNAL_URL", "")
    ).rstrip("/")
    if base:
        return f"{base}{url}" if url.startswith("/") else f"{base}/{url}"
    return url
