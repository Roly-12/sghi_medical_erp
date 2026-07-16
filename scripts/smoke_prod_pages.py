"""Smoke test prod — pages Vercel + API Render (sans auth)."""
import json
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

VERCEL = "https://sghi-medical-erp.vercel.app"
API = "https://sghi-medical-erp.onrender.com"
NETLIFY = "https://precious-sundae-2e2f07.netlify.app"

VERCEL_ROUTES = [
    "/installation", "/accueil", "/a-propos", "/contact", "/login", "/login-staff",
    "/forgot-password", "/reset-password", "/register", "/verify-mfa",
    "/medecins", "/rendez-vous", "/pharmacie-boutique",
    "/mon-espace", "/messages", "/medecin/messagerie", "/mes-resultats", "/mon-plan-soins",
    "/billing", "/secretariat", "/pharmacie-hub", "/medecin", "/medecin/agenda",
    "/laboratoire-hub", "/laboratoire/laborantin-hub", "/laboratoire/biologiste",
    "/laboratoire/biologiste/validation", "/laboratoire/biologiste/resultats",
    "/laboratoire/laborantin/hub", "/comptabilite-hub", "/comptabilite/paiements",
    "/comptabilite/journal", "/infirmerie-hub", "/dashboard", "/patients", "/beds",
    "/hospitalisations", "/doctors", "/infrastructure", "/prescriptions",
    "/consultations", "/agenda", "/infirmerie", "/audit", "/rh", "/settings",
    "/admin/users", "/profil", "/pharmacie/inventaire", "/pharmacie/commandes",
    "/pharmacie/mouvement", "/pharmacie/fournisseurs", "/pharmacie/historique",
    "/laboratory", "/laboratory/results", "/laboratoire/laborantin",
    "/laboratoire/laborantin/samples", "/laboratoire/laborantin/inventory",
    "/laboratoire/laborantin/results", "/reports", "/notifications",
]

PUBLIC_API = [
    "/api/v1/health", "/api/v1/sante", "/api/v1/csrf", "/api/v1/parametres",
    "/api/v1/setup/status", "/api/v1/public/medecins", "/api/v1/public/specialites",
    "/api/v1/public/stats", "/api/v1/public/pharmacie/produits",
    "/api/v1/fhir/metadata", "/api/v1/hl7/capabilities",
]

PROTECTED_API = [
    "/api/v1/me", "/api/v1/patients", "/api/v1/medecins", "/api/v1/dashboard/stats",
    "/api/v1/notifications", "/api/v1/batiments", "/api/v1/lits",
    "/api/v1/hospitalisations", "/api/v1/pharmacy/produits",
    "/api/v1/laboratory/examens", "/api/v1/billing/factures",
    "/api/v1/consultations", "/api/v1/statistiques/mes-statistiques",
    "/api/v1/statistiques/role/MEDECIN", "/api/v1/medecin/rendez-vous-prioritaires",
    "/api/v1/patient/mobile-money-account", "/api/v1/admin/users",
    "/api/v1/audit-logs", "/api/v1/reports/summary",
]


def fetch(url, timeout=25):
    req = urllib.request.Request(url, headers={"User-Agent": "SGHI-Smoke/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read(200).decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        body = e.read(200).decode("utf-8", errors="replace") if e.fp else ""
        return e.code, body
    except Exception as e:
        return -1, str(e)


def check_page(base, path):
    code, _ = fetch(f"{base}{path}")
    ok = code == 200
    return ("page", path, code, ok)


def check_api(path, public=False):
    code, body = fetch(f"{API}{path}")
    if public:
        ok = code == 200
    else:
        ok = code in (401, 403)  # auth requise, pas 404/500
    return ("api", path, code, ok, body[:80] if not ok else "")


def main():
    results = {"ok": [], "fail": []}

    jobs = []
    with ThreadPoolExecutor(max_workers=12) as ex:
        for p in VERCEL_ROUTES:
            jobs.append(ex.submit(check_page, VERCEL, p))
        jobs.append(ex.submit(check_page, NETLIFY, "/"))
        for p in PUBLIC_API:
            jobs.append(ex.submit(check_api, p, True))
        for p in PROTECTED_API:
            jobs.append(ex.submit(check_api, p, False))

        for fut in as_completed(jobs):
            r = fut.result()
            kind, path, code = r[0], r[1], r[2]
            ok = r[3]
            entry = f"{kind:4} {path:45} -> {code}"
            if not ok:
                extra = r[4] if len(r) > 4 else ""
                entry += f"  {extra}"
                results["fail"].append(entry)
            else:
                results["ok"].append(entry)

    print(f"\n=== SMOKE TEST PROD ===")
    print(f"OK: {len(results['ok'])}  |  ECHECS: {len(results['fail'])}\n")
    if results["fail"]:
        print("--- ECHECS ---")
        for line in sorted(results["fail"]):
            print(line)
    else:
        print("Toutes les routes testées sont OK.")
    print(f"\n--- Resume ---")
    print(f"Pages Vercel: {len(VERCEL_ROUTES)} routes")
    print(f"API publiques: {len(PUBLIC_API)}")
    print(f"API protegees (401/403 attendu): {len(PROTECTED_API)}")
    print(f"Netlify: 1")


if __name__ == "__main__":
    main()
