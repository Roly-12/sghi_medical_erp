import pytest
from django.contrib.auth.models import User
from clinical.models import Role, Patient, Medecin
from laboratory.models import TypeExamen, Examen


@pytest.mark.django_db
def test_laboratory_types_require_staff(client):
    assert client.get('/api/v1/laboratory/types').status_code == 401


@pytest.mark.django_db
def test_patient_mes_examens(client):
    user = User.objects.create_user('labo@test.com', 'labo@test.com', 'pass12345')
    Role.objects.create(user=user, role='PATIENT')
    patient = user.patient_profile
    med_user = User.objects.create_user('med@test.com', 'med@test.com', 'pass12345')
    Role.objects.create(user=med_user, role='MEDECIN')
    medecin = med_user.medecin_profile
    type_ex, _ = TypeExamen.objects.get_or_create(
        code='NFS_TEST',
        defaults={'nom': 'NFS', 'prix': 10000},
    )
    Examen.objects.create(patient=patient, medecin=medecin, type_examen=type_ex, statut='PUBLIE')
    client.force_login(user)
    response = client.get('/api/v1/public/examens/mes')
    assert response.status_code == 200
    assert len(response.json()) == 1
