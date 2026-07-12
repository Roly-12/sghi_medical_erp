"""Envoi d'emails — Brevo (HTTPS, compatible Render Free) ou SMTP classique."""
from __future__ import annotations

import json
import logging
import os
import urllib.error
import urllib.request

from django.conf import settings
from django.core.mail import send_mail

logger = logging.getLogger(__name__)


def _smtp_allowed() -> bool:
    """Render Free bloque les ports SMTP — utiliser Brevo (HTTPS) à la place."""
    if os.getenv("SMTP_ON_RENDER", "").lower() in ("true", "1", "yes"):
        return True
    if os.getenv("RENDER", "").lower() in ("true", "1", "yes"):
        return False
    if os.getenv("RENDER_EXTERNAL_URL", "").strip():
        return False
    return bool(getattr(settings, "EMAIL_HOST_PASSWORD", ""))


def email_is_configured() -> bool:
    if os.getenv("BREVO_API_KEY", "").strip():
        return True
    return _smtp_allowed()


def _sender_email() -> str:
    return (
        os.getenv("BREVO_SENDER_EMAIL", "").strip()
        or getattr(settings, "EMAIL_HOST_USER", "")
        or getattr(settings, "DEFAULT_FROM_EMAIL", "")
        or "noreply@sghi-medical.com"
    )


def _send_via_brevo(*, to_email: str, subject: str, plain_message: str, html_message: str | None) -> bool:
    api_key = os.getenv("BREVO_API_KEY", "").strip()
    if not api_key:
        return False
    if api_key.startswith("xsmtpsib-"):
        logger.error(
            "BREVO_API_KEY est une clé SMTP (xsmtpsib-). "
            "Créez une clé API (xkeysib-) dans Brevo → Settings → API Keys & MCP."
        )
        return False

    payload = {
        "sender": {"email": _sender_email(), "name": getattr(settings, "SITE_NAME", "SGHI Medical ERP")},
        "to": [{"email": to_email}],
        "subject": subject,
        "textContent": plain_message,
    }
    if html_message:
        payload["htmlContent"] = html_message

    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        "https://api.brevo.com/v3/smtp/email",
        data=data,
        headers={
            "api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            return resp.status in (200, 201, 202)
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        logger.error("Brevo HTTP %s pour %s: %s", exc.code, to_email, body[:500])
        return False
    except Exception as exc:
        logger.exception("Brevo indisponible pour %s: %s", to_email, exc)
        return False


def _send_via_smtp(*, to_email: str, subject: str, plain_message: str, html_message: str | None) -> bool:
    if not getattr(settings, "EMAIL_HOST_PASSWORD", ""):
        return False
    send_mail(
        subject,
        plain_message,
        settings.DEFAULT_FROM_EMAIL,
        [to_email],
        fail_silently=False,
        html_message=html_message,
    )
    return True


def send_transactional_email(
    *,
    to_email: str,
    subject: str,
    plain_message: str,
    html_message: str | None = None,
) -> bool:
    """Brevo (HTTPS) en priorité — pas de SMTP sur Render Free."""
    brevo_key = os.getenv("BREVO_API_KEY", "").strip()
    if brevo_key:
        ok = _send_via_brevo(
            to_email=to_email,
            subject=subject,
            plain_message=plain_message,
            html_message=html_message,
        )
        if ok:
            return True
        logger.error(
            "Brevo a échoué pour %s — vérifiez BREVO_API_KEY et BREVO_SENDER_EMAIL (expéditeur vérifié).",
            to_email,
        )
        return False

    if not _smtp_allowed():
        logger.error(
            "Email non configuré pour Render : définissez BREVO_API_KEY (+ BREVO_SENDER_EMAIL vérifié sur brevo.com).",
        )
        return False

    try:
        return _send_via_smtp(
            to_email=to_email,
            subject=subject,
            plain_message=plain_message,
            html_message=html_message,
        )
    except Exception as exc:
        logger.exception("SMTP échoué pour %s: %s", to_email, exc)
        return False
