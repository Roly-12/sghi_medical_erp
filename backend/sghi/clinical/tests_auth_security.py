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
    Patient.objects.get_or_create(
        user=patient_user,
        defaults={'nom': 'Test', 'prenom': 'Pat', 'telephone': '081', 'email': 'pat@test.com'},
    )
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
def test_refresh_token_rotates_access(client):
    from django.contrib.auth.models import User
    from clinical.models import Role
    from sghi.jwt_auth import create_refresh_token

    user = User.objects.create_user('refresh@test.com', 'refresh@test.com', 'pass12345')
    Role.objects.create(user=user, role='ADMIN')
    refresh = create_refresh_token(user.id)

    r = client.post(
        '/api/v1/refresh-token',
        data={'refresh_token': refresh},
        content_type='application/json',
    )
    assert r.status_code == 200
    body = r.json()
    assert body['success'] is True
    assert body['access_token']
    assert body['refresh_token']
    assert body['refresh_token'] != refresh


@pytest.mark.django_db
def test_public_medecins_no_auth(client):
    """Annuaire public — même accès web/mobile sans connexion."""
    response = client.get('/api/v1/public/medecins')
    assert response.status_code == 200
    assert isinstance(response.json(), list)


@pytest.mark.django_db
def test_login_rate_limit_by_ip(client):
    from django.core.cache import cache
    cache.clear()
    headers = {'HTTP_X_FORWARDED_FOR': '10.0.0.1'}
    for i in range(6):
        r = client.post(
            '/api/v1/login',
            data={'username': f'user{i}@test.com', 'password': 'wrong'},
            content_type='application/json',
            **headers,
        )
    assert r.status_code == 429
    body = r.json()
    msg = (body.get('error') or body.get('detail') or '').lower()
    assert 'trop de tentatives' in msg


@pytest.mark.django_db
def test_login_account_lockout_after_failures(client):
    from django.core.cache import cache
    from django.contrib.auth.models import User
    from clinical.models import Role

    cache.clear()
    user = User.objects.create_user('lockme@test.com', 'lockme@test.com', 'correctpass')
    Role.objects.create(user=user, role='PATIENT')
    headers = {'HTTP_X_FORWARDED_FOR': '10.0.0.50'}

    for _ in range(4):
        r = client.post(
            '/api/v1/login',
            data={'username': 'lockme@test.com', 'password': 'wrongpass'},
            content_type='application/json',
            **headers,
        )
        assert r.status_code == 401

    r = client.post(
        '/api/v1/login',
        data={'username': 'lockme@test.com', 'password': 'wrongpass'},
        content_type='application/json',
        **headers,
    )
    assert r.status_code == 429
    body = r.json()
    msg = (body.get('detail') or body.get('error') or '').lower()
    assert 'verrouillé' in msg or 'trop de tentatives' in msg


@pytest.mark.django_db
def test_login_clears_lockout_on_success(client):
    from django.core.cache import cache
    from django.contrib.auth.models import User
    from clinical.models import Role, Patient

    cache.clear()
    user = User.objects.create_user('unlock2@test.com', 'unlock2@test.com', 'goodpass123')
    Role.objects.create(user=user, role='PATIENT')
    Patient.objects.get_or_create(
        user=user,
        defaults={'nom': 'U', 'prenom': 'T', 'telephone': '082', 'email': 'unlock2@test.com'},
    )
    headers = {'HTTP_X_FORWARDED_FOR': '10.0.0.51'}

    for _ in range(3):
        client.post(
            '/api/v1/login',
            data={'username': 'unlock2@test.com', 'password': 'bad'},
            content_type='application/json',
            **headers,
        )

    r = client.post(
        '/api/v1/login',
        data={'username': 'unlock2@test.com', 'password': 'goodpass123'},
        content_type='application/json',
        **headers,
    )
    assert r.status_code == 200


@pytest.mark.django_db
def test_mfa_lockout_after_wrong_codes(client):
    from django.core.cache import cache
    from django.contrib.auth.models import User
    from clinical.models import Role
    from sghi.mfa_store import normalize_email, store_pending_login

    cache.clear()
    user = User.objects.create_user('mfa3@test.com', 'mfa3@test.com', 'pass12345')
    Role.objects.create(user=user, role='ADMIN')
    email = normalize_email(user.email)
    store_pending_login(email, user.id, '123456')
    headers = {'HTTP_X_FORWARDED_FOR': '10.0.0.52'}

    for _ in range(4):
        client.post(
            '/api/v1/verify-mfa',
            data={'email': email, 'code': '000000'},
            content_type='application/json',
            **headers,
        )

    r = client.post(
        '/api/v1/verify-mfa',
        data={'email': email, 'code': '000000'},
        content_type='application/json',
        **headers,
    )
    assert r.status_code == 429
