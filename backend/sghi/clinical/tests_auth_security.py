import pytest
from django.contrib.auth.models import User
from clinical.models import Patient, Role


@pytest.mark.django_db
def test_patients_list_requires_auth(client):
    response = client.get('/api/v1/patients')
    assert response.status_code == 401


@pytest.mark.django_db
def test_patients_list_staff_ok(client):
    user = User.objects.create_user('admin@test.com', 'admin@test.com', 'pass12345')
    Role.objects.create(user=user, role='ADMIN')
    client.force_login(user)
    response = client.get('/api/v1/patients')
    assert response.status_code == 200


@pytest.mark.django_db
def test_dashboard_requires_staff(client):
    patient_user = User.objects.create_user('pat@test.com', 'pat@test.com', 'pass12345')
    Role.objects.create(user=patient_user, role='PATIENT')
    Patient.objects.create(user=patient_user, nom='Test', prenom='Pat', telephone='081', email='pat@test.com')
    client.force_login(patient_user)
    response = client.get('/api/v1/dashboard/stats')
    assert response.status_code == 403


@pytest.mark.django_db
def test_public_register_no_auth(client):
    response = client.post('/api/v1/register/patient', data={
        'nom': 'Nouveau',
        'prenom': 'Patient',
        'telephone': '0899999999',
        'email': 'nouveau.patient@test.com',
        'password': 'secret123',
    }, content_type='application/json')
    assert response.status_code == 200
    assert response.json()['success'] is True


@pytest.mark.django_db
def test_mfa_verify_within_ttl(client):
    from django.contrib.auth.models import User
    from clinical.models import Role
    from sghi.mfa_store import store_pending_login, normalize_email

    user = User.objects.create_user('mfa@test.com', 'mfa@test.com', 'pass12345')
    Role.objects.create(user=user, role='ADMIN')
    email = normalize_email(user.email)
    store_pending_login(email, user.id, '123456')

    r = client.post(
        '/api/v1/verify-mfa',
        data={'email': email, 'code': '123456'},
        content_type='application/json',
    )
    assert r.status_code == 200
    assert r.json()['success'] is True
    assert 'access_token' in r.json()


@pytest.mark.django_db
def test_mfa_wrong_code_message(client):
    from django.contrib.auth.models import User
    from clinical.models import Role
    from sghi.mfa_store import store_pending_login, normalize_email

    user = User.objects.create_user('mfa2@test.com', 'mfa2@test.com', 'pass12345')
    Role.objects.create(user=user, role='ADMIN')
    email = normalize_email(user.email)
    store_pending_login(email, user.id, '111111')

    r = client.post(
        '/api/v1/verify-mfa',
        data={'email': email, 'code': '999999'},
        content_type='application/json',
    )
    assert r.status_code == 401
    assert 'incorrect' in r.json()['error'].lower() or 'invalide' in r.json()['error'].lower()


@pytest.mark.django_db
def test_public_medecins_no_auth(client):
    """Annuaire public — même accès web/mobile sans connexion."""
    response = client.get('/api/v1/public/medecins')
    assert response.status_code == 200
    assert isinstance(response.json(), list)
