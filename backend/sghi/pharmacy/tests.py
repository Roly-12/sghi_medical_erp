import pytest
from django.contrib.auth.models import User
from clinical.models import Role


@pytest.mark.django_db
def test_pharmacy_produits_requires_staff(client):
    assert client.get('/api/v1/pharmacy/produits').status_code == 401


@pytest.mark.django_db
def test_pharmacy_produits_staff(client):
    user = User.objects.create_user('pharm@test.com', 'pharm@test.com', 'pass12345')
    Role.objects.create(user=user, role='PHARMACIEN')
    client.force_login(user)
    response = client.get('/api/v1/pharmacy/produits')
    assert response.status_code == 200
