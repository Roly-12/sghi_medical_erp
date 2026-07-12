#!/usr/bin/env python3
"""Génère SECRET_KEY, JWT_SECRET et FERNET_KEY pour la production."""
import secrets

from cryptography.fernet import Fernet


def main() -> None:
    print("SECRET_KEY=" + secrets.token_urlsafe(64))
    print("JWT_SECRET=" + secrets.token_urlsafe(64))
    print("FERNET_KEY=" + Fernet.generate_key().decode())


if __name__ == "__main__":
    main()
