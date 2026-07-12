"""Création du premier super administrateur (CLI ou page web /installation)."""
from django.contrib.auth.models import User
from django.db import transaction

from clinical.models import Role


def system_needs_setup() -> bool:
    return User.objects.count() == 0


def create_super_admin_user(
    *,
    email: str,
    password: str,
    nom: str = "Administrateur",
    prenom: str = "SGHI",
) -> User:
    email = (email or "").strip().lower()
    nom = (nom or "Administrateur").strip() or "Administrateur"
    prenom = (prenom or "SGHI").strip() or "SGHI"

    if not email or "@" not in email:
        raise ValueError("Un email valide est obligatoire.")
    if len(password or "") < 8:
        raise ValueError("Le mot de passe doit contenir au moins 8 caractères.")
    if not system_needs_setup():
        raise PermissionError("L'installation a déjà été effectuée.")
    if User.objects.filter(username__iexact=email).exists():
        raise ValueError("Un compte existe déjà pour cet email.")

    with transaction.atomic():
        user = User.objects.create_user(
            username=email,
            email=email,
            password=password,
            first_name=prenom,
            last_name=nom,
            is_staff=True,
            is_superuser=True,
        )
        Role.objects.update_or_create(user=user, defaults={"role": "SUPER_ADMIN"})
    return user
