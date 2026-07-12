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


def email_is_configured() -> bool:
    if os.getenv("BREVO_API_KEY", "").strip():
        return True
    return bool(getattr(settings, "EMAIL_HOST_PASSWORD", ""))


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
    """Brevo (HTTPS) en priorité — SMTP bloqué sur Render Free."""
    if _send_via_brevo(
        to_email=to_email,
        subject=subject,
        plain_message=plain_message,
        html_message=html_message,
    ):
        return True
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
