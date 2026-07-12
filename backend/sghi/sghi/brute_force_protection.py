"""
Protection anti brute-force — rate limiting IP + verrouillage compte/email.
Utilise le cache Django (Redis en production recommandé).
"""
from __future__ import annotations

import hashlib
import time
from typing import Optional, Tuple

from django.conf import settings
from django.core.cache import cache

# ── Limites IP par route (max requêtes, fenêtre en secondes) ──
IP_ROUTE_LIMITS: dict[str, Tuple[int, int]] = {
    "/api/v1/login": (5, 900),
    "/api/v1/verify-mfa": (5, 900),
    "/api/v1/send-mfa": (3, 900),
    "/api/v1/refresh-token": (30, 900),
    "/api/v1/auth/forgot-password": (3, 3600),
    "/api/v1/auth/reset-password": (5, 3600),
    "/api/v1/register/patient": (5, 3600),
}

# ── Verrouillage après échecs répétés ──
LOGIN_MAX_FAILURES = int(getattr(settings, "BRUTE_FORCE_LOGIN_MAX_FAILURES", 5))
LOGIN_LOCKOUT_SECONDS = int(getattr(settings, "BRUTE_FORCE_LOGIN_LOCKOUT", 1800))

MFA_MAX_FAILURES = int(getattr(settings, "BRUTE_FORCE_MFA_MAX_FAILURES", 5))
MFA_LOCKOUT_SECONDS = int(getattr(settings, "BRUTE_FORCE_MFA_LOCKOUT", 900))

REFRESH_MAX_FAILURES = int(getattr(settings, "BRUTE_FORCE_REFRESH_MAX_FAILURES", 10))
REFRESH_LOCKOUT_SECONDS = int(getattr(settings, "BRUTE_FORCE_REFRESH_LOCKOUT", 600))


def get_client_ip(request) -> str:
    forwarded = request.META.get("HTTP_X_FORWARDED_FOR", "")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.META.get("REMOTE_ADDR", "unknown")


def _norm_path(path: str) -> str:
    return path.rstrip("/").lower()


def match_protected_route(path: str) -> Optional[Tuple[str, int, int]]:
    norm = _norm_path(path)
    for route, (limit, window) in IP_ROUTE_LIMITS.items():
        if norm == route.rstrip("/").lower():
            return route, limit, window
    return None


def _ip_cache_key(route: str, ip: str) -> str:
    route_hash = hashlib.sha256(route.encode()).hexdigest()[:12]
    return f"bf:ip:{route_hash}:{ip}"


def check_ip_rate_limit(route: str, ip: str) -> Tuple[bool, int]:
    """
    Vérifie la limite IP sans incrémenter.
    Retourne (bloqué, secondes_avant_retry).
    """
    matched = IP_ROUTE_LIMITS.get(route)
    if not matched:
        return False, 0
    limit, window = matched
    key = _ip_cache_key(route, ip)
    data = cache.get(key)
    if not data:
        return False, 0
    now = time.time()
    if now - data.get("start", now) > window:
        return False, 0
    if data.get("count", 0) >= limit:
        retry = int(window - (now - data["start"]))
        return True, max(retry, 1)
    return False, 0


def increment_ip_rate_limit(route: str, ip: str) -> Tuple[bool, int]:
    """Incrémente le compteur IP. Retourne (bloqué, secondes_avant_retry)."""
    matched = IP_ROUTE_LIMITS.get(route)
    if not matched:
        return False, 0
    limit, window = matched
    key = _ip_cache_key(route, ip)
    now = time.time()
    data = cache.get(key) or {"count": 0, "start": now}
    if now - data.get("start", now) > window:
        data = {"count": 0, "start": now}
    data["count"] = data.get("count", 0) + 1
    cache.set(key, data, window + 60)
    if data["count"] > limit:
        retry = int(window - (now - data["start"]))
        return True, max(retry, 1)
    return False, 0


def _identity_key(scope: str, identifier: str) -> str:
    ident = (identifier or "").strip().lower()[:128]
    return f"bf:{scope}:{hashlib.sha256(ident.encode()).hexdigest()[:16]}"


def _lock_state(scope: str, identifier: str) -> dict:
    return cache.get(_identity_key(scope, identifier)) or {
        "failures": 0,
        "locked_until": 0.0,
    }


def is_identity_locked(scope: str, identifier: str) -> Tuple[bool, int]:
    data = _lock_state(scope, identifier)
    now = time.time()
    locked_until = float(data.get("locked_until") or 0)
    if locked_until > now:
        return True, max(int(locked_until - now), 1)
    return False, 0


def record_identity_failure(
    scope: str,
    identifier: str,
    max_failures: int,
    lockout_seconds: int,
) -> Tuple[bool, int]:
    """Enregistre un échec. Retourne (verrouillé, secondes)."""
    if not identifier:
        return False, 0
    key = _identity_key(scope, identifier)
    now = time.time()
    data = _lock_state(scope, identifier)
    locked_until = float(data.get("locked_until") or 0)
    if locked_until > now:
        return True, max(int(locked_until - now), 1)

    data["failures"] = int(data.get("failures") or 0) + 1
    if data["failures"] >= max_failures:
        data["locked_until"] = now + lockout_seconds
        data["failures"] = 0
    cache.set(key, data, lockout_seconds + 3600)
    if float(data.get("locked_until") or 0) > now:
        return True, max(int(data["locked_until"] - now), 1)
    return False, 0


def clear_identity(scope: str, identifier: str) -> None:
    if identifier:
        cache.delete(_identity_key(scope, identifier))


def lockout_message(retry_seconds: int, kind: str = "accès") -> str:
    minutes = max(retry_seconds // 60, 1)
    return (
        f"Trop de tentatives — {kind} temporairement verrouillé. "
        f"Réessayez dans {minutes} minute{'s' if minutes > 1 else ''}."
    )


# Raccourcis login / MFA / refresh
def check_login_lockout(username: str) -> Tuple[bool, int]:
    return is_identity_locked("login", username)


def record_login_failure(username: str) -> Tuple[bool, int]:
    return record_identity_failure(
        "login", username, LOGIN_MAX_FAILURES, LOGIN_LOCKOUT_SECONDS
    )


def clear_login_attempts(username: str) -> None:
    clear_identity("login", username)


def check_mfa_lockout(email: str) -> Tuple[bool, int]:
    return is_identity_locked("mfa", email)


def record_mfa_failure(email: str) -> Tuple[bool, int]:
    return record_identity_failure("mfa", email, MFA_MAX_FAILURES, MFA_LOCKOUT_SECONDS)


def clear_mfa_attempts(email: str) -> None:
    clear_identity("mfa", email)


def record_refresh_failure(ip: str) -> Tuple[bool, int]:
    return record_identity_failure(
        "refresh", ip, REFRESH_MAX_FAILURES, REFRESH_LOCKOUT_SECONDS
    )


def clear_refresh_attempts(ip: str) -> None:
    clear_identity("refresh", ip)
