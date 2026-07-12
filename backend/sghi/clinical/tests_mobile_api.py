"""
Tests API mobile patient — avec base de données réelle.
Exécution : pytest clinical/tests_mobile_api.py -v
"""
import json

import pytest
from django.contrib.auth.models import User

from clinical.models import Patient, Role

HOST = {"HTTP_HOST": "localhost"}
PREFIX = "/api/v1"


@pytest.fixture
def patient_user(db):
    user, _ = User.objects.get_or_create(
        username="mobile_test_patient",
        defaults={"email": "mobile_patient@test.com", "first_name": "Test", "last_name": "Patient"},
    )
    user.set_password("pass12345")
    user.save()
    Role.objects.get_or_create(user=user, defaults={"role": "PATIENT"})
    Patient.objects.get_or_create(
        user=user,
        defaults={
            "nom": "Patient",
            "prenom": "Mobile",
            "telephone": "0600000099",
            "email": "mobile_patient@test.com",
        },
    )
    return user


@pytest.fixture
def patient_client(client, patient_user):
    client.force_login(patient_user)
    return client


MOBILE_GET_PATHS = [
    f"{PREFIX}/mobile/push/pending",
    f"{PREFIX}/mobile/notifications",
    f"{PREFIX}/mobile/conversations",
    f"{PREFIX}/mobile/mes/plans-soin",
    f"{PREFIX}/mobile/mes/constantes/tendances",
    f"{PREFIX}/mobile/mes/rappels-medicaments",
    f"{PREFIX}/mobile/mes/suivi-post-op",
    f"{PREFIX}/mobile/mes/hospitalisation-recente",
    f"{PREFIX}/public/rendez-vous/mes",
    f"{PREFIX}/public/pharmacie/commandes/mes",
    f"{PREFIX}/public/examens/mes",
    f"{PREFIX}/statistiques/mes-statistiques",
    f"{PREFIX}/patient/mobile-money-account",
    f"{PREFIX}/me",
    f"{PREFIX}/profile",
]


@pytest.mark.django_db
def test_mobile_get_endpoints_no_500(patient_client):
    failures = []
    for path in MOBILE_GET_PATHS:
        r = patient_client.get(path, **HOST)
        if r.status_code >= 500:
            failures.append(f"GET {path} -> {r.status_code}: {r.content[:300]}")
    assert not failures, "\n".join(failures)


@pytest.mark.django_db
def test_mobile_notifications_format(patient_client):
    r = patient_client.get(f"{PREFIX}/mobile/notifications", **HOST)
    assert r.status_code == 200
    data = r.json()
    assert isinstance(data, list)
    for item in data:
        assert "title" in item
        assert "message" in item
        assert "type" in item


@pytest.mark.django_db
def test_mobile_unauthenticated_returns_401(client):
  paths = [
      f"{PREFIX}/mobile/notifications",
      f"{PREFIX}/mobile/mes/plans-soin",
      f"{PREFIX}/statistiques/mes-statistiques",
  ]
  for path in paths:
      r = client.get(path, **HOST)
      assert r.status_code in (401, 403), f"{path} -> {r.status_code}"


@pytest.mark.django_db
def test_sync_push_patient_creation_blocked(client):
    r = client.post(
        f"{PREFIX}/sync/push",
        data=json.dumps({"entity": "patient", "data": {"nom": "Hack", "prenom": "X"}}),
        content_type="application/json",
        **HOST,
    )
    assert r.status_code in (400, 401)


@pytest.mark.django_db
def test_public_endpoints_no_500(client):
    paths = [
        f"{PREFIX}/public/medecins",
        f"{PREFIX}/public/specialites",
        f"{PREFIX}/public/stats",
        f"{PREFIX}/public/pharmacie/produits",
        f"{PREFIX}/health",
        f"{PREFIX}/parametres",
    ]
    failures = []
    for path in paths:
        r = client.get(path, **HOST)
        if r.status_code >= 500:
            failures.append(f"GET {path} -> {r.status_code}")
    assert not failures, "\n".join(failures)
