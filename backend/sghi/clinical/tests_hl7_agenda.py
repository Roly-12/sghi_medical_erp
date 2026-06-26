import json
import pytest
from django.contrib.auth.models import User
from clinical.models import Patient, Role, Medecin, RendezVous
from datetime import timedelta
from django.utils import timezone


@pytest.fixture
def staff_user(db):
    user = User.objects.create_user('staff_hl7', 'staff_hl7@test.com', 'pass123')
    Role.objects.create(user=user, role='ADMIN')
    return user


@pytest.mark.django_db
def test_hl7_capabilities(client):
    r = client.get('/api/v1/hl7/capabilities')
    assert r.status_code == 200
    assert 'HL7' in r.json()['standard']


@pytest.mark.django_db
def test_hl7_parse_adt(client, staff_user):
    client.force_login(staff_user)
    msg = (
        'MSH|^~\\&|SGHI|BRAZZ|LIS|SGHI|20260602120000||ADT^A01|1|P|2.5\r'
        'PID|1||P001^^^SGHI||Dupont^Jean||19800101|M\r'
    )
    r = client.post(
        '/api/v1/hl7/message',
        data=json.dumps({'message': msg}),
        content_type='application/json',
    )
    assert r.status_code == 200
    body = r.json()
    assert body['action'] == 'admit'
    assert body['patientName'] == 'Dupont Jean'


@pytest.mark.django_db
def test_agenda_staff_list(client, staff_user):
    user = User.objects.create_user('dr_ag', 'dr_ag@test.com', 'pass')
    Role.objects.create(user=user, role='MEDECIN')
    med = Medecin.objects.create(user=user, specialite='Généraliste', telephone='08', email='dr_ag@test.com')
    patient = Patient.objects.create(nom='Ag', prenom='Test', telephone='0844444444')
    RendezVous.objects.create(
        patient=patient,
        medecin=med,
        date_heure=timezone.now() + timedelta(days=1),
        statut='DEMANDE',
    )
    client.force_login(staff_user)
    r = client.get('/api/v1/agenda/rendez-vous')
    assert r.status_code == 200
    assert len(r.json()) >= 1


@pytest.mark.django_db
def test_fhir_appointment_bundle(client, staff_user):
    client.force_login(staff_user)
    r = client.get('/api/v1/fhir/Appointment')
    assert r.status_code == 200
    assert r.json()['resourceType'] == 'Bundle'
