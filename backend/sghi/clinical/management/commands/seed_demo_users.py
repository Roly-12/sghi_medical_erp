from django.core.management.base import BaseCommand
from django.contrib.auth.models import User

from clinical.models import Role, Patient, Medecin, Batiment, Service, Chambre, Lit
from clinical.extended_models import UserLoginMeta

DEMO_USERS = [
    ('admin@sghi.local', 'Admin', 'SGHI', 'ADMIN', 'admin123'),
    ('secretaire@sghi.local', 'Grace', 'Mputu', 'SECRETAIRE', 'secretaire123'),
    ('medecin@sghi.local', 'Jean', 'Mukendi', 'MEDECIN', 'medecin123'),
    ('infirmier@sghi.local', 'Marie', 'Kabongo', 'INFIRMIER', 'infirmier123'),
    ('pharmacien@sghi.local', 'Paul', 'Ilunga', 'PHARMACIEN', 'pharmacien123'),
    ('laborantin@sghi.local', 'Sarah', 'Mwamba', 'LABORANTIN', 'laborantin123'),
    ('biologiste@sghi.local', 'Eric', 'Kabila', 'BIOLOGISTE', 'biologiste123'),
    ('comptable@sghi.local', 'Claire', 'Mavoungou', 'COMPTABLE', 'comptable123'),
    ('patient.demo@sghi.local', 'Patient', 'Demo', 'PATIENT', 'patient123'),
]


class Command(BaseCommand):
    help = (
        'Comptes de DÉMONSTRATION uniquement (dev local). '
        'NE PAS utiliser en production ni après hébergement — '
        'utiliser create_super_admin à la place.'
    )

    def handle(self, *args, **options):
        self.stdout.write(
            self.style.WARNING(
                'ATTENTION : comptes de démo avec mots de passe connus — dev uniquement.\n'
                'En production / correction : python manage.py create_super_admin\n'
            )
        )
        self.stdout.write('Création des utilisateurs de démonstration...\n')

        for email, prenom, nom, role_code, password in DEMO_USERS:
            user, created = User.objects.get_or_create(
                username=email,
                defaults={
                    'email': email,
                    'first_name': prenom,
                    'last_name': nom,
                    'is_staff': role_code != 'PATIENT',
                },
            )
            if created:
                user.set_password(password)
                user.save()
                self.stdout.write(self.style.SUCCESS(f'  + {email} ({role_code})'))
            else:
                user.set_password(password)
                user.save()
                self.stdout.write(f'  ~ {email} mis à jour')

            Role.objects.update_or_create(
                user=user,
                defaults={'role': role_code},
            )
            UserLoginMeta.objects.update_or_create(
                user=user,
                defaults={'password_visible': password, 'show_credentials_popup': False},
            )

            if role_code == 'PATIENT':
                Patient.objects.update_or_create(
                    user=user,
                    defaults={
                        'nom': nom,
                        'prenom': prenom,
                        'telephone': '+243900000001',
                        'email': email,
                    },
                )
            elif role_code == 'MEDECIN':
                Medecin.objects.get_or_create(
                    user=user,
                    defaults={
                        'specialite': 'Médecine générale',
                        'telephone': '+243900000002',
                        'email': email,
                        'est_visible_portail': True,
                    },
                )

        # Structure hospitalière minimale
        batiment, _ = Batiment.objects.get_or_create(nom='Bâtiment Principal', defaults={'adresse': 'Brazzaville'})
        service, _ = Service.objects.get_or_create(nom='Médecine générale', batiment=batiment)
        chambre, _ = Chambre.objects.get_or_create(numero='101', service=service, defaults={'capacite': 2})
        for n in ('A', 'B'):
            Lit.objects.get_or_create(numero=n, chambre=chambre)

        from laboratory.models import TypeExamen
        from datetime import date, timedelta
        from pharmacy.models import ProduitPharmaceutique, Fournisseur
        TypeExamen.objects.get_or_create(code='NFS', defaults={
            'nom': 'Numération formule sanguine', 'prix': 15000, 'delai_resultat_heures': 24,
        })
        TypeExamen.objects.get_or_create(code='GLY', defaults={
            'nom': 'Glycémie', 'prix': 8000, 'delai_resultat_heures': 4,
        })
        fournisseur, _ = Fournisseur.objects.get_or_create(
            code='FOUR-DEMO', defaults={
                'nom': 'Fournisseur Demo', 'contact_personne': 'Contact',
                'telephone': '+242060000099', 'email': 'fournisseur@sghi.local', 'adresse': 'Brazzaville',
            },
        )
        ProduitPharmaceutique.objects.get_or_create(code='PARA500', defaults={
            'nom': 'Paracétamol 500mg', 'quantite_stock': 100, 'seuil_alerte': 20,
            'prix_achat': 500, 'prix_vente': 800, 'lot': 'LOT-DEMO',
            'date_fabrication': date.today() - timedelta(days=30),
            'date_peremption': date.today() + timedelta(days=365),
            'fournisseur': fournisseur, 'necessite_ordonnance': False,
        })

        from clinical.models import CodeCIM10, DisponibiliteMedecin
        from datetime import time
        codes_cim = [
            ('J06.9', 'Infection aiguë des voies respiratoires supérieures', 'X'),
            ('I10', 'Hypertension essentielle', 'IX'),
            ('E11', 'Diabète sucré de type 2', 'IV'),
            ('A09', 'Diarrhée et gastro-entérite', 'I'),
            ('M54.5', 'Lombalgie', 'XIII'),
        ]
        for code, lib, chap in codes_cim:
            CodeCIM10.objects.get_or_create(code=code, defaults={'libelle': lib, 'chapitre': chap})

        med = Medecin.objects.filter(user__email='medecin@sghi.local').first()
        if med:
            for dow in range(0, 5):
                DisponibiliteMedecin.objects.get_or_create(
                    medecin=med, jour_semaine=dow,
                    defaults={'heure_debut': time(8, 0), 'heure_fin': time(17, 0), 'duree_rdv_minutes': 30},
                )

        self.stdout.write(self.style.SUCCESS('\n=== IDENTIFIANTS DE CONNEXION ==='))
        self.stdout.write('Email = identifiant | Mot de passe ci-dessous\n')
        for email, _, _, role_code, password in DEMO_USERS:
            self.stdout.write(f'  [{role_code:12}] {email:30} / {password}')
        self.stdout.write(self.style.WARNING('\nSuperuser existant : utilisez vos identifiants admin Django.'))
        self.stdout.write('MFA : obligatoire pour tous (patients et staff) — code dans le terminal ([SGHI MFA])\n')
        self.stdout.write('Staff : connexion via /login-staff (avec MFA)\n')
