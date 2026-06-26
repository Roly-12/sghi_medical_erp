"""JWT access/refresh tokens for API clients (web SPA + mobile)."""
from datetime import datetime, timedelta
import uuid

import jwt
from django.conf import settings


def create_access_token(user_id, role, expires_delta=None):
    if not expires_delta:
        expires_delta = timedelta(hours=1)  # 1 heure au lieu de 24h
    
    payload = {
        'user_id': user_id,
        'role': role,
        'type': 'access',
        'exp': datetime.utcnow() + expires_delta,
        'iat': datetime.utcnow(),
        'jti': str(uuid.uuid4()),  # Identifiant unique du token
    }
    return jwt.encode(payload, settings.JWT_SECRET, algorithm='HS256')

def create_refresh_token(user_id):
    payload = {
        'user_id': user_id,
        'type': 'refresh',
        'exp': datetime.utcnow() + timedelta(days=7),  # 7 jours
        'iat': datetime.utcnow(),
        'jti': str(uuid.uuid4()),
    }
    return jwt.encode(payload, settings.JWT_SECRET, algorithm='HS256')


def decode_token(token: str) -> dict:
    return jwt.decode(token, settings.SECRET_KEY, algorithms=['HS256'])


def rotate_refresh_token(refresh_token: str) -> tuple[str, str] | None:
    """Valide un refresh token et retourne (access, refresh) renouvelés."""
    try:
        payload = decode_token(refresh_token)
        if payload.get('type') != 'refresh':
            return None
        user_id = payload['user_id']
        return create_access_token(user_id), create_refresh_token(user_id)
    except jwt.PyJWTError:
        return None
