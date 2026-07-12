import pytest
from datetime import timedelta
from django.contrib.auth.models import User
from django.utils import timezone
from clinical.models import Role, Patient
from billing.models import Assurance, Facture


@pytest.mark.django_db
def test_assurances_require_auth(client):
    assert client.get('/api/v1/billing/assurances').status_code == 401


@pytest.mark.django_db
def test_create_assurance_staff(client):
    user = User.objects.create_user('sec@test.com', 'sec@test.com', 'pass12345')
    Role.objects.create(user=user, role='SECRETAIRE')
    client.force_login(user)
    response = client.post('/api/v1/billing/assurances', data={
        'nom': 'Mutuelle Test',
        'code': 'MT',
        'taux_reduction': 15,
        'contact': 'Agent',
        'telephone': '081',
        'email': 'mutuelle@test.com',
    }, content_type='application/json')
    assert response.status_code == 200
    assert Assurance.objects.filter(code='MT').exists()


@pytest.mark.django_db
def test_patient_sees_own_factures(client):
    user = User.objects.create_user('fact@test.com', 'fact@test.com', 'pass12345')
    Role.objects.create(user=user, role='PATIENT')
    patient = user.patient_profile
    patient.nom = 'Fact'
    patient.prenom = 'Pat'
    patient.telephone = '081'
    patient.save(update_fields=['nom', 'prenom', 'telephone'])
    Facture.objects.create(patient=patient, date_echeance=timezone.now().date() + timedelta(days=30))
    client.force_login(user)
    response = client.get('/api/v1/billing/factures')
    assert response.status_code == 200
    assert len(response.json()) >= 1
