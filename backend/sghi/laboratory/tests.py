import pytest
from django.contrib.auth.models import User
from clinical.models import Role, Patient, Medecin
from laboratory.models import TypeExamen, Examen


@pytest.mark.django_db
def test_laboratory_types_require_staff(client):
    assert client.get('/api/laboratory/types').status_code == 401


@pytest.mark.django_db
def test_patient_mes_examens(client):
    user = User.objects.create_user('labo@test.com', 'labo@test.com', 'pass12345')
    Role.objects.create(user=user, role='PATIENT')
    patient = Patient.objects.create(user=user, nom='Labo', prenom='Pat', telephone='081', email='labo@test.com')
    med_user = User.objects.create_user('med@test.com', 'med@test.com', 'pass12345')
    Role.objects.create(user=med_user, role='MEDECIN')
    medecin = Medecin.objects.create(user=med_user, specialite='Généraliste', telephone='082', email='med@test.com')
    type_ex = TypeExamen.objects.create(nom='NFS', code='NFS', prix=10000)
    Examen.objects.create(patient=patient, medecin=medecin, type_examen=type_ex, statut='PUBLIE')
    client.force_login(user)
    response = client.get('/api/public/examens/mes')
    assert response.status_code == 200
    assert len(response.json()) == 1
