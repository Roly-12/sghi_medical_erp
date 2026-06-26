import pytest
from django.contrib.auth.models import User
from clinical.models import Patient, Role


@pytest.mark.django_db
def test_health_endpoint(client):
    response = client.get('/api/v1/health')
    assert response.status_code == 200
    assert response.json()['status'] == 'ok'


@pytest.mark.django_db
def test_create_and_list_patients(client):
    user = User.objects.create_user('staff@test.com', 'staff@test.com', 'pass123')
    Role.objects.create(user=user, role='ADMIN')
    client.force_login(user)
    response = client.post('/api/v1/patients', data={
        'nom': 'Dupont',
        'prenom': 'Jean',
        'telephone': '0812345678',
        'email': 'jean@test.com',
    }, content_type='application/json')
    assert response.status_code == 200
    body = response.json()
    assert body['success'] is True

    listed = client.get('/api/v1/patients')
    assert listed.status_code == 200
    assert listed.json()['total'] >= 1


@pytest.mark.django_db
def test_login_invalid_credentials(client):
    response = client.post('/api/v1/login', data={
        'username': 'nobody',
        'password': 'wrong',
    }, content_type='application/json')
    assert response.status_code == 401
