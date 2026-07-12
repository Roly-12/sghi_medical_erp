import json
import uuid

import pytest
from django.contrib.auth.models import User

from clinical.models import Role

PREFIX = "/api/v1"


@pytest.fixture
def staff_client(client, db):
    user, _ = User.objects.get_or_create(
        username="staff_compte_test",
        defaults={"email": "staff_compte@test.com"},
    )
    user.set_password("pass12345")
    user.is_staff = True
    user.save()
    Role.objects.get_or_create(user=user, defaults={"role": "ADMIN"})
    client.force_login(user)
    return client


@pytest.mark.django_db
def test_medecin_compte_post_ok(staff_client):
    payload = {
        "email": f"newdoc-{uuid.uuid4().hex[:8]}@test.com",
        "nom": "Dupont",
        "prenom": "Jean",
        "specialite": "Generaliste",
        "telephone": "0600000001",
        "password": "secret1234",
    }
    r = staff_client.post(
        f"{PREFIX}/medecins/compte",
        data=json.dumps(payload),
        content_type="application/json",
        HTTP_HOST="localhost",
    )
    assert r.status_code == 200, r.content
    data = r.json()
    assert data.get("success") is True


@pytest.mark.django_db
def test_medecin_compte_get_method_not_allowed(staff_client):
    r = staff_client.get(f"{PREFIX}/medecins/compte", HTTP_HOST="localhost")
    assert r.status_code == 405
