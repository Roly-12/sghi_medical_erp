"""
Smoke tests API — détecte les erreurs 500 sur les routes utilisées par le frontend.
Exécution : pytest sghi/tests_api_smoke.py -v --tb=short
"""
import json
from datetime import date

import pytest
from django.contrib.auth.models import User

from clinical.models import Patient, Medecin, Role
from laboratory.models import Examen, TypeExamen


HOST = {"HTTP_HOST": "localhost"}
PREFIX = "/api/v1"


def _ids(db):
    patient = Patient.objects.first()
    medecin = Medecin.objects.first()
    examen = Examen.objects.first()
    type_ex = TypeExamen.objects.first()
    user = User.objects.filter(is_superuser=True).first()
    return {
        "patient_id": patient.id if patient else 1,
        "medecin_id": medecin.id if medecin else 1,
        "examen_id": examen.id if examen else 1,
        "type_examen_id": type_ex.id if type_ex else 1,
        "user_id": user.id if user else 1,
        "facture_id": 1,
        "hospitalisation_id": 1,
        "produit_id": 1,
        "rdv_id": 1,
        "conversation_id": 1,
        "plan_id": 1,
        "consultation_id": 1,
        "prescription_id": 1,
        "sample_id": examen.id if examen else 1,
    }


@pytest.fixture
def admin_client(client, db):
    user = User.objects.filter(is_superuser=True).first()
    if not user:
        user = User.objects.create_superuser("smoke_admin", "smoke@test.com", "pass12345")
        Role.objects.get_or_create(user=user, defaults={"role": "SUPER_ADMIN"})
    client.force_login(user)
    return client


@pytest.fixture
def lab_client(client, db):
    user, _ = User.objects.get_or_create(
        username="smoke_laborantin",
        defaults={"email": "labo_smoke@test.com"},
    )
    if not user.password:
        user.set_password("pass12345")
        user.save()
    Role.objects.get_or_create(user=user, defaults={"role": "LABORANTIN"})
    client.force_login(user)
    return client


@pytest.fixture
def bio_client(client, db):
    user, _ = User.objects.get_or_create(
        username="smoke_biologiste",
        defaults={"email": "bio_smoke@test.com"},
    )
    if not user.password:
        user.set_password("pass12345")
        user.save()
    Role.objects.get_or_create(user=user, defaults={"role": "BIOLOGISTE"})
    client.force_login(user)
    return client


@pytest.fixture
def patient_client(client, db):
    user, _ = User.objects.get_or_create(
        username="smoke_patient",
        defaults={"email": "pat_smoke@test.com"},
    )
    user.set_password("pass12345")
    user.save()
    Role.objects.get_or_create(user=user, defaults={"role": "PATIENT"})
    Patient.objects.get_or_create(
        user=user,
        defaults={
            "nom": "Smoke",
            "prenom": "Patient",
            "telephone": "0600000001",
            "email": "pat_smoke@test.com",
        },
    )
    client.force_login(user)
    return client


def _get_paths(ids):
    today = date.today().isoformat()
    return [
        f"{PREFIX}/health",
        f"{PREFIX}/csrf",
        f"{PREFIX}/parametres",
        f"{PREFIX}/public/medecins",
        f"{PREFIX}/public/specialites",
        f"{PREFIX}/public/stats",
        f"{PREFIX}/public/pharmacie/produits",
        f"{PREFIX}/patients",
        f"{PREFIX}/medecins",
        f"{PREFIX}/batiments",
        f"{PREFIX}/services",
        f"{PREFIX}/chambres",
        f"{PREFIX}/lits",
        f"{PREFIX}/lits/disponibles",
        f"{PREFIX}/hospitalisations",
        f"{PREFIX}/hospitalisations/actives",
        f"{PREFIX}/pharmacy/fournisseurs",
        f"{PREFIX}/pharmacy/produits",
        f"{PREFIX}/pharmacy/produits/stats",
        f"{PREFIX}/pharmacy/produits/critiques",
        f"{PREFIX}/pharmacy/mouvements",
        f"{PREFIX}/laboratory/types",
        f"{PREFIX}/laboratory/examens",
        f"{PREFIX}/laboratory/examens/stats",
        f"{PREFIX}/laboratory/examens/en-attente",
        f"{PREFIX}/laboratory/examens/a-valider",
        f"{PREFIX}/billing/factures",
        f"{PREFIX}/billing/factures/stats",
        f"{PREFIX}/billing/assurances",
        f"{PREFIX}/billing/patient-assurances",
        f"{PREFIX}/billing/paiements/recents",
        f"{PREFIX}/billing/journal",
        f"{PREFIX}/clinical/prescriptions",
        f"{PREFIX}/rh/personnel",
        f"{PREFIX}/rh/planning",
        f"{PREFIX}/dashboard/stats",
        f"{PREFIX}/reports/summary",
        f"{PREFIX}/notifications",
        f"{PREFIX}/audit-logs",
        f"{PREFIX}/consultations",
        f"{PREFIX}/consultations/cim10",
        f"{PREFIX}/infirmerie/alertes/doses-omises",
        f"{PREFIX}/agenda/rendez-vous",
        f"{PREFIX}/pharmacy/commandes-patients",
        f"{PREFIX}/pharmacy/commandes-patients/a-facturer",
        f"{PREFIX}/laborantin/dashboard/kpis",
        f"{PREFIX}/laborantin/dashboard/urgent-validations",
        f"{PREFIX}/laborantin/dashboard/recent-orders",
        f"{PREFIX}/laborantin/samples",
        f"{PREFIX}/laborantin/samples?status=EN_COURS",
        f"{PREFIX}/laborantin/technician-workload",
        f"{PREFIX}/statistiques/mes-statistiques",
        f"{PREFIX}/statistiques/role/LABORANTIN",
        f"{PREFIX}/statistiques/role/BIOLOGISTE",
        f"{PREFIX}/statistiques/{ids['user_id']}",
        f"{PREFIX}/admin/users",
        f"{PREFIX}/admin/password-requests",
        f"{PREFIX}/profile",
        f"{PREFIX}/me",
        f"{PREFIX}/medecin/suggestion-ia?diagnostic=fievre",
        f"{PREFIX}/medecin/rendez-vous-prioritaires",
        f"{PREFIX}/export/hospitalisations",
        f"{PREFIX}/export/pharmacy/produits",
        f"{PREFIX}/export/laboratoire/examens",
        f"{PREFIX}/export/factures",
        f"{PREFIX}/fhir/metadata",
        f"{PREFIX}/hl7/capabilities",
        f"{PREFIX}/patients/{ids['patient_id']}",
        f"{PREFIX}/billing/patients/{ids['patient_id']}/eligibility",
        f"{PREFIX}/infirmerie/constantes/patient/{ids['patient_id']}",
        f"{PREFIX}/infirmerie/plans-soin/patient/{ids['patient_id']}",
        f"{PREFIX}/consultations/documents/patient/{ids['patient_id']}",
        f"{PREFIX}/public/medecins/{ids['medecin_id']}/creneaux?date={today}",
    ]


@pytest.mark.django_db
def test_smoke_get_endpoints_no_500(admin_client, db):
    ids = _ids(db)
    failures = []
    for path in _get_paths(ids):
        r = admin_client.get(path, **HOST)
        if r.status_code >= 500:
            body = r.content.decode("utf-8", errors="replace")[:400]
            failures.append(f"GET {path} -> {r.status_code}: {body}")
    assert not failures, "\n".join(failures)


@pytest.mark.django_db
def test_smoke_laborantin_get_no_500(lab_client, db):
    paths = [
        f"{PREFIX}/laborantin/dashboard/kpis",
        f"{PREFIX}/laborantin/samples",
        f"{PREFIX}/laborantin/dashboard/recent-orders",
        f"{PREFIX}/laboratory/types",
        f"{PREFIX}/laboratory/examens",
    ]
    failures = []
    for path in paths:
        r = lab_client.get(path, **HOST)
        if r.status_code >= 500:
            failures.append(f"GET {path} -> {r.status_code}")
    assert not failures, "\n".join(failures)


@pytest.mark.django_db
def test_smoke_biologiste_get_no_500(bio_client, db):
    paths = [
        f"{PREFIX}/laboratory/examens/a-valider",
        f"{PREFIX}/laboratory/examens/stats",
        f"{PREFIX}/laboratory/examens",
        f"{PREFIX}/statistiques/mes-statistiques",
        f"{PREFIX}/statistiques/role/BIOLOGISTE",
    ]
    failures = []
    for path in paths:
        r = bio_client.get(path, **HOST)
        if r.status_code >= 500:
            body = r.content.decode("utf-8", errors="replace")[:400]
            failures.append(f"GET {path} -> {r.status_code}: {body}")
    assert not failures, "\n".join(failures)


@pytest.mark.django_db
def test_smoke_patient_public_get_no_500(patient_client, db):
    paths = [
        f"{PREFIX}/public/rendez-vous/mes",
        f"{PREFIX}/public/pharmacie/commandes/mes",
        f"{PREFIX}/public/examens/mes",
        f"{PREFIX}/mobile/mes/plans-soin",
        f"{PREFIX}/mobile/mes/constantes/tendances",
    ]
    failures = []
    for path in paths:
        r = patient_client.get(path, **HOST)
        if r.status_code >= 500:
            failures.append(f"GET {path} -> {r.status_code}: {r.content[:200]}")
    assert not failures, "\n".join(failures)


@pytest.mark.django_db
def test_smoke_post_endpoints_no_500(admin_client, db):
    """POST critiques — 4xx accepté, pas de 500."""
    ids = _ids(db)
    patient = Patient.objects.first()
    if not patient:
        pytest.skip("Aucun patient en base de test")
    posts = [
        (f"{PREFIX}/laboratory/types", {"nom": "Urée", "code": "URE_SMOKE", "prix": 3000, "delai_resultat_heures": 24}),
    ]
    if ids["medecin_id"] and ids["type_examen_id"]:
        posts.append((f"{PREFIX}/laboratory/examens", {
            "patient_id": patient.id,
            "medecin_id": ids["medecin_id"],
            "type_examen_id": ids["type_examen_id"],
            "ordonnance_externe": False,
        }))
    failures = []
    for path, payload in posts:
        r = admin_client.post(path, data=json.dumps(payload), content_type="application/json", **HOST)
        if r.status_code >= 500:
            body = r.content.decode("utf-8", errors="replace")[:400]
            failures.append(f"POST {path} -> {r.status_code}: {body}")
    assert not failures, "\n".join(failures)
