"""
Vérifications pré-hébergement — Redis + audit API + tests.
Usage : python pre_deploy_check.py
"""
import os
import subprocess
import sys

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "sghi.settings")

import django

django.setup()

from django.conf import settings
from django.core.cache import cache


def check_redis() -> bool:
    url = os.getenv("REDIS_URL", "").strip()
    if not url:
        print("WARN  REDIS_URL non défini — cache LocMem (non recommandé en production)")
        return False
    backend = settings.CACHES["default"]["BACKEND"]
    print(f"INFO  Cache backend : {backend}")
    print(f"INFO  REDIS_URL      : {url}")
    try:
        cache.set("pre_deploy_ping", "ok", 10)
        val = cache.get("pre_deploy_ping")
        if val != "ok":
            print("FAIL  Redis : écriture/lecture cache échouée")
            return False
        print("OK    Redis connecté et opérationnel")
        return True
    except Exception as exc:
        print(f"FAIL  Redis inaccessible : {exc}")
        return False


def run_script(name: str, cmd: list) -> bool:
    print(f"\n--- {name} ---")
    result = subprocess.run(cmd, cwd=os.path.dirname(__file__))
    if result.returncode != 0:
        print(f"FAIL  {name} (code {result.returncode})")
        return False
    print(f"OK    {name}")
    return True


def main():
    print("=== SGHI PRE-DEPLOY CHECK ===\n")
    redis_ok = check_redis()

    py = sys.executable
    audit_ok = run_script("Audit endpoints", [py, "audit_endpoints.py"])
    mobile_ok = run_script(
        "Tests mobile API",
        [py, "-m", "pytest", "clinical/tests_mobile_api.py", "-q", "--tb=line"],
    )
    smoke_ok = run_script(
        "Tests smoke API",
        [py, "-m", "pytest", "sghi/tests_api_smoke.py", "-q", "--tb=line"],
    )
    auth_ok = run_script(
        "Tests sécurité auth",
        [py, "-m", "pytest", "clinical/tests_auth_security.py", "-q", "--tb=line"],
    )

    print("\n=== RÉSUMÉ ===")
    print(f"  Redis      : {'OK' if redis_ok else 'ÉCHEC'}")
    print(f"  Audit API  : {'OK' if audit_ok else 'ÉCHEC'}")
    print(f"  Mobile     : {'OK' if mobile_ok else 'ÉCHEC'}")
    print(f"  Smoke      : {'OK' if smoke_ok else 'ÉCHEC'}")
    print(f"  Auth       : {'OK' if auth_ok else 'ÉCHEC'}")

    if not all([audit_ok, mobile_ok, smoke_ok, auth_ok]):
        sys.exit(1)
    if not redis_ok and not settings.DEBUG:
        print("\nWARN  Production sans Redis — brute-force et cache non partagés entre workers.")
        sys.exit(1)
    print("\nPrêt pour l'hébergement API (vérifiez DEBUG=False et SECRET_KEY en prod).")


if __name__ == "__main__":
    main()
