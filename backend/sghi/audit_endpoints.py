"""
Audit endpoints SGHI — détecte 500, 422 et conflits de routes évidents.
Usage : python audit_endpoints.py
"""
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

# Routes statiques qui ne doivent JAMAIS renvoyer 422 (conflit {id})
ROUTE_SMOKE_STATIC = [
    "/laboratory/examens/a-valider",
    "/laboratory/examens/en-attente",
    "/laboratory/examens/stats",
    "/laboratory/examens/export",
    "/laboratory/types",
    "/consultations/cim10",
    "/consultations/export",
    "/statistiques/mes-statistiques",
    "/statistiques/role/LABORANTIN",
    "/billing/factures/stats",
    "/billing/factures/export",
    "/pharmacy/commandes-patients/a-facturer",
    "/laborantin/dashboard/kpis",
    "/laborantin/samples",
    "/mobile/notifications",
    "/mobile/conversations",
    "/mobile/push/pending",
    "/patients/by-uuid/00000000-0000-0000-0000-000000000001",
]

MOBILE_GET = [
    "/mobile/mes/plans-soin",
    "/mobile/mes/constantes/tendances",
    "/public/medecins",
    "/public/stats",
]

GET_ENDPOINTS = [
    "/health", "/parametres", "/patients", "/medecins", "/lits", "/lits/disponibles",
    "/hospitalisations", "/hospitalisations/actives", "/batiments", "/services", "/chambres",
    "/pharmacy/produits", "/pharmacy/produits/stats", "/pharmacy/produits/critiques",
    "/pharmacy/mouvements", "/pharmacy/fournisseurs", "/pharmacy/commandes-patients",
    "/laboratory/types", "/laboratory/examens", "/laboratory/examens/stats",
    "/laboratory/examens/a-valider", "/laboratory/examens/en-attente",
    "/billing/factures", "/billing/factures/stats", "/billing/assurances",
    "/billing/patient-assurances", "/billing/paiements/recents", "/billing/journal",
    "/clinical/prescriptions", "/consultations", "/consultations/cim10",
    "/infirmerie/alertes/doses-omises", "/agenda/rendez-vous",
    "/laborantin/dashboard/kpis", "/laborantin/samples",
    "/laborantin/dashboard/recent-orders", "/laborantin/dashboard/urgent-validations",
    "/laborantin/technician-workload", "/statistiques/mes-statistiques",
    "/statistiques/role/BIOLOGISTE", "/dashboard/stats", "/reports/summary",
    "/notifications", "/audit-logs", "/admin/users", "/admin/password-requests",
    "/profile", "/me", "/public/medecins", "/public/specialites", "/public/stats",
    "/public/pharmacie/produits", "/rh/personnel", "/rh/planning",
    "/mobile/conversations", "/mobile/push/pending", "/mobile/notifications", "/fhir/metadata", "/hl7/capabilities",
]


def main():
    user = User.objects.filter(is_superuser=True).first()
    if not user:
        print("ERREUR: aucun superuser")
        sys.exit(1)

    from clinical.models import Patient, Medecin
    patient = Patient.objects.first()
    medecin = Medecin.objects.first()
    today = date.today().isoformat()

    dynamic = []
    if patient:
        dynamic += [
            f"/patients/{patient.id}",
            f"/infirmerie/constantes/patient/{patient.id}",
            f"/billing/patients/{patient.id}/eligibility",
            f"/consultations/documents/patient/{patient.id}",
        ]
    if medecin:
        dynamic.append(f"/public/medecins/{medecin.id}/creneaux?date={today}")
    dynamic.append(f"/statistiques/{user.id}")

    c = Client()
    c.force_login(user)

    errors_500 = []
    errors_422 = []
    ok = 0

    for rel in ROUTE_SMOKE_STATIC:
        path = f"{PREFIX}{rel}"
        r = c.get(path, **HOST)
        if r.status_code == 422:
            errors_422.append((path, r.content.decode()[:200]))
        elif r.status_code >= 500:
            errors_500.append((path, r.status_code, r.content.decode()[:200]))
        else:
            ok += 1

    for rel in GET_ENDPOINTS + MOBILE_GET + dynamic:
        path = f"{PREFIX}{rel}"
        r = c.get(path, **HOST)
        if r.status_code >= 500:
            errors_500.append((path, r.status_code, r.content.decode()[:200]))
        else:
            ok += 1

    # POST body vide → détecte payload: dict non corrigé
    post_probes = [
        ("/refresh-token", {"refresh_token": "invalid"}),
        ("/sync/push", {"action": "register_token", "token": "test-audit"}),
    ]
    for rel, body in post_probes:
        path = f"{PREFIX}{rel}"
        r = c.post(path, data=json.dumps(body), content_type="application/json", **HOST)
        if r.status_code == 422:
            errors_422.append((f"POST {path}", r.content.decode()[:200]))
        elif r.status_code >= 500:
            errors_500.append((f"POST {path}", r.status_code, r.content.decode()[:200]))
        else:
            ok += 1

    print(f"=== AUDIT API SGHI ===")
    print(f"OK: {ok} requêtes")
    print(f"Erreurs 500: {len(errors_500)}")
    print(f"Erreurs 422 (suspect conflit route / payload): {len(errors_422)}")

    if errors_422:
        print("\n--- 422 (à corriger) ---")
        for item in errors_422:
            print(f"  {item[0]}")
            print(f"    {item[1][:150]}")

    if errors_500:
        print("\n--- 500 (à corriger) ---")
        for item in errors_500:
            print(f"  [{item[1]}] {item[0]}")
            print(f"    {item[2][:150]}")

    if errors_500 or errors_422:
        sys.exit(1)
    print("\nAucune erreur 500 ni 422 sur les routes auditées.")


if __name__ == "__main__":
    main()
