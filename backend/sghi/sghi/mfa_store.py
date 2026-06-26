"""Stockage MFA / pending login — une seule entrée cache (code + user_id)."""
from datetime import datetime, timedelta

from django.core.cache import cache
from django.utils import timezone

MFA_TTL = 300  # 5 minutes


def normalize_email(email: str) -> str:
    return (email or '').strip().lower()


def _key(email: str) -> str:
    return f'sghi:mfa_pending:{normalize_email(email)}'


def _parse_expires(data: dict) -> bool:
    """True si expiré."""
    raw = data.get('expires_at')
    if not raw:
        return True
    try:
        expires = datetime.fromisoformat(raw.replace('Z', '+00:00'))
        if timezone.is_naive(expires):
            expires = timezone.make_aware(expires, timezone.get_current_timezone())
    except (TypeError, ValueError):
        return True
    return timezone.now() > expires


def _sync_legacy_dict(email: str, code: str, user_id: int | None = None) -> None:
    """Miroir en mémoire (reload serveur / cache LocMem par worker)."""
    try:
        from sghi.security import mfa_codes
    except ImportError:
        return
    expires = timezone.now() + timedelta(seconds=MFA_TTL)
    entry = {'code': str(code).strip(), 'expires_at': expires}
    if user_id is not None:
        entry['user_id'] = int(user_id)
    mfa_codes[email] = entry


def _clear_legacy_dict(email: str) -> None:
    try:
        from sghi.security import mfa_codes
        mfa_codes.pop(email, None)
    except ImportError:
        pass


def store_pending_login(email: str, user_id: int, mfa_code: str) -> None:
    """Enregistre user + code MFA dans la même clé (source de vérité)."""
    email = normalize_email(email)
    code = str(mfa_code).strip()
    cache.set(
        _key(email),
        {
            'user_id': int(user_id),
            'code': code,
            'expires_at': (timezone.now() + timedelta(seconds=MFA_TTL)).isoformat(),
        },
        MFA_TTL,
    )
    _sync_legacy_dict(email, code, user_id)


def refresh_pending_login(email: str, user_id: int, mfa_code: str) -> None:
    store_pending_login(email, user_id, mfa_code)


def get_pending_user_id(email: str) -> int | None:
    email = normalize_email(email)
    data = cache.get(_key(email))
    if not data or _parse_expires(data):
        return None
    return data.get('user_id')


def verify_and_consume_pending(email: str, code: str) -> tuple[int | None, str | None]:
    """
    Vérifie le code et consomme la session MFA.
    Retourne (user_id, message_erreur).
    """
    email = normalize_email(email)
    submitted = str(code or '').strip()
    if not submitted:
        return None, 'Code requis'

    key = _key(email)
    data = cache.get(key)
    if not data:
        return None, 'Session expirée — reconnectez-vous et demandez un nouveau code'

    if _parse_expires(data):
        cache.delete(key)
        return None, 'Code expiré (5 min) — cliquez sur « Renvoyer le code »'

    stored_code = str(data.get('code', '')).strip()
    if stored_code != submitted:
        return None, 'Code incorrect — vérifiez le dernier code reçu (ou renvoyez-en un)'

    user_id = data.get('user_id')
    cache.delete(key)
    _clear_legacy_dict(email)
    if not user_id:
        return None, 'Session invalide — reconnectez-vous'
    return int(user_id), None


# --- Rétrocompat (security.envoyer_code_mfa) ---
def store_mfa_code(email: str, code: str) -> None:
    """Duplique le code sur l'entrée pending si elle existe."""
    email = normalize_email(email)
    key = _key(email)
    data = cache.get(key) or {}
    if data.get('user_id'):
        data['code'] = str(code).strip()
        data['expires_at'] = (timezone.now() + timedelta(seconds=MFA_TTL)).isoformat()
        cache.set(key, data, MFA_TTL)


def verify_mfa_code(email: str, code: str) -> bool:
    uid, err = verify_and_consume_pending(email, code)
    if uid and not err:
        return True
    return False
