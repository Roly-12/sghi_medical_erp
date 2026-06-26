"""Inscription patient — compte utilisateur + dossier patient."""
from datetime import date
from typing import Optional

from django.contrib.auth.models import User
from django.db import transaction
from ninja import Router, Schema

from .models import Patient, Role

router = Router(auth=None)


class PatientRegisterSchema(Schema):
    nom: str
    prenom: str
    telephone: str
    email: str
    password: str
    date_naissance: Optional[date] = None


def _email_taken(email: str) -> bool:
    email = email.strip().lower()
    if User.objects.filter(email__iexact=email).exists():
        return True
    if Patient.objects.filter(email__iexact=email).exclude(email='').exists():
        return True
    return False


@router.post('/register/patient')
@transaction.atomic
def register_patient(request, payload: PatientRegisterSchema):
    email = payload.email.strip().lower()
    if not email:
        return {'success': False, 'error': 'Email obligatoire'}
    if _email_taken(email):
        return {'success': False, 'error': 'Cet email est déjà utilisé'}
    if User.objects.filter(username__iexact=email).exists():
        return {'success': False, 'error': 'Cet email est déjà utilisé'}

    if len(payload.password) < 8:
        return {'success': False, 'error': 'Mot de passe minimum 8 caractères'}

    user = User.objects.create_user(
        username=email,
        email=email,
        password=payload.password,
        first_name=payload.prenom,
        last_name=payload.nom,
    )
    patient = Patient.objects.create(
        user=user,
        nom=payload.nom,
        prenom=payload.prenom,
        telephone=payload.telephone,
        email=email,
        date_naissance=payload.date_naissance,
    )
    Role.objects.create(user=user, role='PATIENT')

    return {
        'success': True,
        'message': 'Compte patient créé. Connectez-vous avec votre email.',
        'patient_id': patient.id,
        'email': email,
    }
