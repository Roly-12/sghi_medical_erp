"""Simulation paiements multi-moyens — MTN, Airtel, Orange, carte, espèces, virement."""
from __future__ import annotations

import re
import secrets
from decimal import Decimal
from typing import Any

from django.contrib.auth.hashers import check_password
from django.db import transaction

from billing.models import Facture, Paiement
from clinical.models import MobileMoneyAccount
from clinical.services import enregistrer_paiement_avec_journal

MODE_ALIASES: dict[str, str] = {
    "MTN": "MTN",
    "MTN_MOBILE_MONEY": "MTN",
    "MTN_MOBILE_MONEY_TEST": "MTN",
    "AIRTEL": "AIRTEL",
    "ORANGE": "ORANGE",
    "CARTE": "CARTE",
    "CARD": "CARTE",
    "ESPECES": "ESPECES",
    "CASH": "ESPECES",
    "VIREMENT": "VIREMENT",
    "BANK": "VIREMENT",
    "MOBILE": "MTN",
}

MOBILE_MODES = frozenset({"MTN", "AIRTEL", "ORANGE"})
USSD_CODES = {"MTN": "*182#", "AIRTEL": "*310#", "ORANGE": "*144#"}
STAFF_MODES = frozenset({"ESPECES", "CARTE", "VIREMENT", "MTN", "AIRTEL", "ORANGE"})
PATIENT_MODES = frozenset({"MTN", "AIRTEL", "ORANGE", "CARTE"})


def normalize_mode(raw: str | None) -> str:
    key = (raw or "").strip().upper().replace("-", "_").replace(" ", "_")
    if key in MODE_ALIASES:
        return MODE_ALIASES[key]
    low = (raw or "").strip().lower()
    return MODE_ALIASES.get(low, key)


def _validate_card(details: dict | None, reference: str) -> str:
    details = details or {}
    digits = re.sub(r"\D", "", reference or details.get("card_number", ""))
    if len(digits) < 13:
        raise ValueError("Numéro de carte invalide (simulation)")
    last4 = digits[-4:]
    return f"SIM-CARTE-{last4}-{secrets.token_hex(3).upper()}"


def _validate_mobile_code(patient_id: int | None, code: str | None, required: bool) -> None:
    if not required:
        return
    if not code or not re.fullmatch(r"\d{4}", str(code).strip()):
        raise ValueError("Code de confirmation mobile (4 chiffres) requis")
    if not patient_id:
        raise ValueError("Profil patient requis pour le paiement mobile")
    try:
        account = MobileMoneyAccount.objects.get(patient_id=patient_id)
    except MobileMoneyAccount.DoesNotExist:
        raise ValueError("Compte mobile money non configuré — renseignez-le dans votre profil")
    stored = account.code_confirmation
    if stored.startswith("pbkdf2_") or stored.startswith("argon2"):
        ok = check_password(code, stored)
    else:
        ok = stored == code
    if not ok:
        raise ValueError("Code de confirmation incorrect")


@transaction.atomic
def simulate_payment(
    *,
    facture: Facture,
    montant: Decimal | float,
    mode_raw: str,
    reference: str = "",
    user=None,
    role: str,
    patient_id: int | None = None,
    code_confirmation: str | None = None,
    payment_details: dict | None = None,
    skip_eligibility: bool = False,
) -> dict[str, Any]:
    from billing.services import verifier_eligibilite_paiement

    mode = normalize_mode(mode_raw)
    amount = Decimal(str(montant))
    if amount <= 0:
        raise ValueError("Montant invalide")
    if facture.est_soldee():
        raise ValueError("Facture déjà soldée")
    restant = Decimal(str(facture.montant_restant()))
    if amount > restant:
        raise ValueError(f"Montant trop élevé. Restant : {restant} FCFA")

    if role == "PATIENT":
        if mode not in PATIENT_MODES:
            raise ValueError("Mode de paiement non autorisé pour le patient")
        if not skip_eligibility:
            ok, msg = verifier_eligibilite_paiement(
                facture.patient_id, mode, facture_id=facture.id
            )
            if not ok:
                raise ValueError(msg or "Paiement non éligible")
        if mode in MOBILE_MODES:
            _validate_mobile_code(facture.patient_id, code_confirmation, required=True)
    elif role in ("COMPTABLE", "ADMIN", "SUPER_ADMIN"):
        if mode not in STAFF_MODES:
            raise ValueError("Mode de paiement non pris en charge")
        if mode in MOBILE_MODES and code_confirmation:
            _validate_mobile_code(facture.patient_id, code_confirmation, required=False)
    elif role not in ("ADMIN", "SUPER_ADMIN"):
        raise ValueError("Enregistrement de paiement non autorisé")

    ref = (reference or "").strip()
    simulation: dict[str, Any] = {"mode": mode, "simulated": True}

    if mode in MOBILE_MODES:
        phone = re.sub(r"\D", "", ref.split("-")[0] if ref else "") or "000000000"
        token = secrets.token_hex(3).upper()
        ref = ref or f"SIM-{mode}-{phone[-4:]}-{token}"
        simulation.update(
            {
                "ussd": USSD_CODES.get(mode, ""),
                "operator": mode,
                "message": f"Simulation {mode} : composez {USSD_CODES.get(mode, '')} et validez {amount} FCFA",
            }
        )
    elif mode == "CARTE":
        ref = _validate_card(payment_details, ref)
        simulation["message"] = "Simulation carte bancaire — transaction approuvée"
    elif mode == "VIREMENT":
        ref = ref or f"SIM-VIR-{secrets.token_hex(4).upper()}"
        simulation["message"] = "Simulation virement — fonds reçus"
    elif mode == "ESPECES":
        ref = ref or f"SIM-ESP-{secrets.token_hex(3).upper()}"
        simulation["message"] = "Paiement espèces enregistré"

    paiement = enregistrer_paiement_avec_journal(
        facture.id,
        amount,
        mode,
        reference=ref,
        user=user,
    )
    facture.refresh_from_db()

    return {
        "success": True,
        "paiement_id": paiement.id,
        "reference": ref,
        "reste_a_payer": float(facture.montant_restant()),
        "est_soldee": facture.est_soldee(),
        "statut": facture.statut,
        "simulation": simulation,
    }
