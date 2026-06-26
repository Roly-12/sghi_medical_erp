from cryptography.fernet import Fernet
from django.conf import settings
import base64

# Récupérer ou générer la clé
def get_cipher():
    key = getattr(settings, 'FERNET_KEY', None)
    if not key:
        key = Fernet.generate_key().decode()
        settings.FERNET_KEY = key
    return Fernet(key.encode() if isinstance(key, str) else key)

cipher = get_cipher()

def encrypt_id(value):
    """Chiffre un ID en string"""
    if value is None:
        return None
    return cipher.encrypt(str(value).encode()).decode()

def decrypt_id(encrypted):
    """Déchiffre un ID en entier"""
    if encrypted is None:
        return None
    return int(cipher.decrypt(encrypted.encode()).decode())