import pytest
from django.contrib.auth.models import User
from clinical.models import Patient, Role, CodeCIM10, Consultation, Medecin


@pytest.mark.django_db
def test_health_and_sante(client):
    for path in ('/api/v1/health', '/api/v1/sante'):
        r = client.get(path)
        assert r.status_code == 200
        assert 'status' in r.json()


def _staff_client(client):
    user = User.objects.create_user('staff_fhir', 'staff_fhir@test.com', 'pass123')
    Role.objects.create(user=user, role='ADMIN')
    client.force_login(user)
    return client


@pytest.mark.django_db
def test_fhir_patient_bundle(client):
    _staff_client(client)
    Patient.objects.create(nom='Test', prenom='FHIR', telephone='0811111111')
    r = client.get('/api/v1/fhir/Patient')
    assert r.status_code == 200
    assert r.json()['resourceType'] == 'Bundle'


@pytest.mark.django_db
def test_fhir_encounter_and_practitioner(client):
    user = User.objects.create_user('dr_fhir', 'dr_fhir@test.com', 'pass123')
    Role.objects.create(user=user, role='MEDECIN')
    med = Medecin.objects.create(user=user, specialite='Généraliste', telephone='08', email='dr_fhir@test.com')
    patient = Patient.objects.create(nom='Enc', prenom='Test', telephone='0833333333')
    from clinical.models import Batiment, Service, Chambre, Lit, Hospitalisation
    bat = Batiment.objects.create(nom='A')
    svc = Service.objects.create(nom='Med', batiment=bat)
    ch = Chambre.objects.create(numero='1', service=svc)
    lit = Lit.objects.create(numero='L1', chambre=ch, occupe=False)
    Hospitalisation.objects.create(patient=patient, lit=lit, medecin_referent=med, statut='ACTIVE')
    client.force_login(user)
    enc = client.get('/api/v1/fhir/Encounter')
    assert enc.status_code == 200
    assert enc.json()['total'] >= 1
    prac = client.get('/api/v1/fhir/Practitioner')
    assert prac.status_code == 200
    assert prac.json()['resourceType'] == 'Bundle'
    meta = client.get('/api/v1/fhir/metadata')
    assert meta.status_code == 200
    assert meta.json()['software']['name'] == 'SGHI Medical ERP'


@pytest.mark.django_db
def test_cim10_and_consultation(client):
    user = User.objects.create_user('doc@test.com', 'doc@test.com', 'pass123')
    Role.objects.create(user=user, role='MEDECIN')
    cim = CodeCIM10.objects.create(code='Z00.0', libelle='Examen médical général', chapitre='XXI')
    patient = Patient.objects.create(nom='A', prenom='B', telephone='0822222222')
    med = Medecin.objects.create(user=user, specialite='Généraliste', telephone='08', email='doc@test.com')
    Consultation.objects.create(patient=patient, medecin=med, code_cim10=cim)
    client.force_login(user)
    r = client.get('/api/v1/consultations/cim10')
    assert r.status_code == 200
    assert len(r.json()) >= 1


@pytest.mark.django_db
def test_patients_pagination(client):
    _staff_client(client)
    for i in range(3):
        Patient.objects.create(nom=f'N{i}', prenom='P', telephone=f'080000000{i}')
    r = client.get('/api/v1/patients?page=1&page_size=2')
    assert r.status_code == 200
    body = r.json()
    assert body['total'] >= 3
    assert len(body['items']) == 2


@pytest.mark.django_db
def test_metrics_endpoint(client):
    r = client.get('/api/v1/metrics')
    assert r.status_code == 200
    assert b'sghi_patients_total' in r.content


@pytest.mark.django_db
def test_dashboard_stats_cached(client):
    _staff_client(client)
    r1 = client.get('/api/v1/dashboard/stats')
    r2 = client.get('/api/v1/dashboard/stats')
    assert r1.status_code == 200
    assert r2.status_code == 200
    assert 'taux_occupation' in r1.json()
