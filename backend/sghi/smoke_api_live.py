"""Smoke test API sur la base de développement (pas la base de test pytest)."""
import json
import os
import sys
from datetime import date

import django

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "sghi.settings")
django.setup()

from django.contrib.auth.models import User
from django.test import Client

PREFIX = "/api/v1"
HOST = {"HTTP_HOST": "localhost"}


def main():
    user = User.objects.filter(is_superuser=True).first()
    if not user:
        print("ERREUR: aucun superuser")
        sys.exit(1)

    from clinical.models import Patient, Medecin
    from laboratory.models import Examen, TypeExamen

    patient = Patient.objects.first()
    medecin = Medecin.objects.first()
    examen = Examen.objects.first()
    type_ex = TypeExamen.objects.first()

    ids = {
        "patient_id": patient.id if patient else 0,
        "medecin_id": medecin.id if medecin else 0,
        "examen_id": examen.id if examen else 0,
        "type_examen_id": type_ex.id if type_ex else 0,
        "user_id": user.id,
    }

    today = date.today().isoformat()
    paths = [
        f"{PREFIX}/health",
        f"{PREFIX}/parametres",
        f"{PREFIX}/patients",
        f"{PREFIX}/medecins",
        f"{PREFIX}/lits",
        f"{PREFIX}/hospitalisations",
        f"{PREFIX}/pharmacy/produits",
        f"{PREFIX}/laboratory/types",
        f"{PREFIX}/laboratory/examens",
        f"{PREFIX}/billing/factures",
        f"{PREFIX}/clinical/prescriptions",
        f"{PREFIX}/consultations",
        f"{PREFIX}/consultations/cim10",
        f"{PREFIX}/infirmerie/alertes/doses-omises",
        f"{PREFIX}/agenda/rendez-vous",
        f"{PREFIX}/pharmacy/commandes-patients",
        f"{PREFIX}/laborantin/dashboard/kpis",
        f"{PREFIX}/laborantin/samples",
        f"{PREFIX}/laborantin/dashboard/recent-orders",
        f"{PREFIX}/laborantin/dashboard/urgent-validations",
        f"{PREFIX}/statistiques/mes-statistiques",
        f"{PREFIX}/dashboard/stats",
        f"{PREFIX}/admin/users",
        f"{PREFIX}/profile",
        f"{PREFIX}/public/medecins",
        f"{PREFIX}/public/stats",
    ]
    if patient:
        paths += [
            f"{PREFIX}/patients/{patient.id}",
            f"{PREFIX}/infirmerie/constantes/patient/{patient.id}",
            f"{PREFIX}/billing/patients/{patient.id}/eligibility",
        ]
    if medecin:
        paths.append(f"{PREFIX}/public/medecins/{medecin.id}/creneaux?date={today}")

    c = Client()
    c.force_login(user)

    failures = []
    ok = 0
    for path in paths:
        r = c.get(path, **HOST)
        if r.status_code >= 500:
            body = r.content.decode("utf-8", errors="replace")[:300]
            failures.append((path, r.status_code, body))
        else:
            ok += 1

  # POST smoke
    posts = []
    if patient and medecin and type_ex:
        posts.append((f"{PREFIX}/laboratory/examens", {
            "patient_id": patient.id,
            "medecin_id": medecin.id,
            "type_examen_id": type_ex.id,
            "ordonnance_externe": False,
        }))
    if examen:
        posts.append((f"{PREFIX}/laborantin/samples/{examen.id}/assign", {"technician_id": user.id}))

    for path, payload in posts:
        r = c.post(path, data=json.dumps(payload), content_type="application/json", **HOST)
        if r.status_code >= 500:
            body = r.content.decode("utf-8", errors="replace")[:300]
            failures.append((f"POST {path}", r.status_code, body))
        else:
            ok += 1

    print(f"OK: {ok} requêtes sans erreur 500")
    if failures:
        print(f"ÉCHECS: {len(failures)}")
        for path, code, body in failures:
            print(f"  [{code}] {path}")
            print(f"    {body[:200]}")
        sys.exit(1)
    print("Tous les endpoints testés répondent sans erreur 500.")


if __name__ == "__main__":
    main()
