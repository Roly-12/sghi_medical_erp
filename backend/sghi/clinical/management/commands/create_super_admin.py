"""
Crée le premier super administrateur SGHI sur une base vide.

Usage CLI (serveur uniquement) :
    python manage.py create_super_admin

Sur l'application hébergée, le correcteur utilise plutôt :
    https://votre-domaine/installation
"""
from getpass import getpass

from django.core.management.base import BaseCommand, CommandError

from clinical.bootstrap_admin import create_super_admin_user, system_needs_setup


class Command(BaseCommand):
    help = (
        "Crée le premier super administrateur (CLI). "
        "Sur l'app hébergée, préférez la page /installation."
    )

    def add_arguments(self, parser):
        parser.add_argument("--email", type=str, help="Email = identifiant de connexion")
        parser.add_argument("--nom", type=str, default="", help="Nom de famille")
        parser.add_argument("--prenom", type=str, default="", help="Prénom")
        parser.add_argument("--password", type=str, help="Mot de passe ou SGHI_ADMIN_PASSWORD")
        parser.add_argument("--no-input", action="store_true")
        parser.add_argument("--force", action="store_true", help="Autorisé seulement si aucun user")

    def handle(self, *args, **options):
        if not system_needs_setup() and not options["force"]:
            self.stdout.write(
                self.style.WARNING(
                    "Des comptes existent déjà. Utilisez /login-staff ou --force (CLI)."
                )
            )
            return

        email = (options["email"] or "").strip().lower()
        nom = (options["nom"] or "").strip()
        prenom = (options["prenom"] or "").strip()
        password = options["password"]

        if not email:
            if options["no_input"]:
                raise CommandError("--email requis avec --no-input")
            email = input("Email (identifiant de connexion) : ").strip().lower()
        if not nom:
            nom = "Administrateur" if options["no_input"] else (input("Nom [Administrateur] : ").strip() or "Administrateur")
        if not prenom:
            prenom = "SGHI" if options["no_input"] else (input("Prénom [SGHI] : ").strip() or "SGHI")

        if not password:
            import os
            password = os.environ.get("SGHI_ADMIN_PASSWORD", "").strip()
        if not password:
            if options["no_input"]:
                raise CommandError("Mot de passe requis (--password ou SGHI_ADMIN_PASSWORD)")
            password = getpass("Mot de passe : ")
            confirm = getpass("Confirmer le mot de passe : ")
            if password != confirm:
                raise CommandError("Les mots de passe ne correspondent pas.")

        try:
            user = create_super_admin_user(
                email=email,
                password=password,
                nom=nom,
                prenom=prenom,
            )
        except (ValueError, PermissionError) as exc:
            raise CommandError(str(exc)) from exc

        self.stdout.write(self.style.SUCCESS("\n=== Super administrateur créé ==="))
        self.stdout.write(f"  Identifiant : {user.email}")
        self.stdout.write("  Connexion web : /login-staff")
