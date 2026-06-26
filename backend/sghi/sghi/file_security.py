"""Sécurité fichiers — scan antivirus (ClamAV) et chiffrement AES-256 au repos (Fernet)."""
from __future__ import annotations

import logging
import os
import socket
from typing import Tuple

from cryptography.fernet import Fernet, InvalidToken
from django.conf import settings

logger = logging.getLogger(__name__)

# Extensions autorisées pour uploads publics
ALLOWED_UPLOAD_EXTENSIONS = frozenset({'png', 'jpg', 'jpeg', 'gif', 'webp', 'pdf'})


def _fernet() -> Fernet:
    key = getattr(settings, 'FERNET_KEY', None) or os.getenv('FERNET_KEY', '')
    if not key:
        raise RuntimeError('FERNET_KEY requis pour le chiffrement des fichiers')
    return Fernet(key.encode() if isinstance(key, str) else key)


def encrypt_bytes_at_rest(data: bytes) -> bytes:
    """Chiffrement AES-256 via Fernet (clé 256 bits)."""
    return _fernet().encrypt(data)


def decrypt_bytes_at_rest(data: bytes) -> bytes:
    try:
        return _fernet().decrypt(data)
    except InvalidToken as exc:
        raise ValueError('Fichier chiffré invalide ou clé incorrecte') from exc


def scan_file_content(data: bytes, filename: str = '') -> Tuple[bool, str]:
    """
    Scan antivirus : ClamAV (clamd) si CLAMAV_HOST défini, sinon heuristique légère.
    Retourne (ok, message).
    """
    if not data:
        return False, 'Fichier vide'

    ext = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''
    if ext and ext not in ALLOWED_UPLOAD_EXTENSIONS:
        return False, f'Extension non autorisée: .{ext}'

    # Signatures binaires dangereuses (PE, script embarqué)
    dangerous = (b'MZ', b'<?php', b'<script', b'#!/bin/', b'powershell')
    head = data[:512].lower()
    for sig in dangerous:
        if sig.lower() in head:
            return False, 'Contenu potentiellement malveillant détecté'

    host = os.getenv('CLAMAV_HOST', '').strip()
    if host:
        try:
            port = int(os.getenv('CLAMAV_PORT', '3310'))
            with socket.create_connection((host, port), timeout=5) as sock:
                sock.sendall(b'zINSTREAM\0')
                chunk_size = 2048
                offset = 0
                while offset < len(data):
                    chunk = data[offset:offset + chunk_size]
                    offset += len(chunk)
                    sock.sendall(len(chunk).to_bytes(4, 'big') + chunk)
                sock.sendall(b'\0\0\0\0')
                response = sock.recv(4096).decode('utf-8', errors='ignore')
            if 'OK' in response and 'FOUND' not in response:
                return True, 'Scan ClamAV OK'
            return False, f'ClamAV: {response.strip() or "menace détectée"}'
        except OSError as exc:
            logger.warning('ClamAV indisponible (%s) — repli heuristique', exc)

    return True, 'Scan heuristique OK'
