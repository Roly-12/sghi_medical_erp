"""Vide la base pour réafficher /installation (prod ou dev).

Usage (Render Shell) :
    python manage.py reset_for_installation --confirm

Ne pas utiliser seed_demo_users en production.
"""
from django.core.management import call_command
from django.core.management.base import BaseCommand, CommandError


class Command(BaseCommand):
    help = "Supprime toutes les données et prépare la page /installation (base vide)."

    def add_arguments(self, parser):
        parser.add_argument(
            "--confirm",
            action="store_true",
            help="Confirme la suppression irréversible de toutes les données.",
        )

    def handle(self, *args, **options):
        if not options["confirm"]:
            raise CommandError(
                "Opération destructive : relancez avec --confirm pour vider la base."
            )
        call_command("flush", "--no-input")
        self.stdout.write(
            self.style.SUCCESS(
                "Base vidée. Ouvrez /installation pour créer le super administrateur."
            )
        )
