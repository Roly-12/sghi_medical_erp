from datetime import datetime

from ninja import Router, Schema
from ninja.errors import HttpError
from django.shortcuts import get_object_or_404
from typing import Optional
from django.contrib.auth.hashers import make_password
from sghi.api_auth import require_auth, get_patient_profile, get_user_role
from .models import MobileMoneyAccount, Patient

router = Router()

class MobileMoneyAccountIn(Schema):
    nom_du_compte: str
    numero_paiement: str
    code_confirmation: str = ""

class MobileMoneyAccountOut(Schema):
    id: int
    nom_du_compte: str
    numero_paiement: str
    created_at: datetime
    updated_at: datetime

def _serialize_mobile_money_account(account: MobileMoneyAccount) -> MobileMoneyAccountOut:
    return MobileMoneyAccountOut(
        id=account.id,
        nom_du_compte=account.nom_du_compte,
        numero_paiement=account.numero_paiement,
        created_at=account.created_at,
        updated_at=account.updated_at,
    )


@router.get("/patient/mobile-money-account", response={200: Optional[MobileMoneyAccountOut]})
def get_patient_mobile_money_account(request):
    user, status, body = require_auth(request)
    if status:
        raise HttpError(status, body.get("error", "Authentification requise"))

    patient_profile = get_patient_profile(user)
    if not patient_profile:
        return None

    account = MobileMoneyAccount.objects.filter(patient=patient_profile).first()
    if not account:
        return None
    return _serialize_mobile_money_account(account)

@router.post("/patient/mobile-money-account", response=MobileMoneyAccountOut)
def create_or_update_patient_mobile_money_account(request, payload: MobileMoneyAccountIn):
    user, status, body = require_auth(request)
    if status:
        raise HttpError(status, body.get("error", "Authentification requise"))

    patient_profile = get_patient_profile(user)
    if not patient_profile:
        raise HttpError(403, "Profil patient introuvable.")

    defaults = {
        "nom_du_compte": payload.nom_du_compte.strip(),
        "numero_paiement": payload.numero_paiement.strip(),
    }
    code = (payload.code_confirmation or "").strip()
    if code:
        if len(code) != 4 or not code.isdigit():
            raise HttpError(400, "Le code de confirmation doit contenir 4 chiffres")
        defaults["code_confirmation"] = make_password(code)
    else:
        try:
            existing = MobileMoneyAccount.objects.get(patient=patient_profile)
            defaults["code_confirmation"] = existing.code_confirmation
        except MobileMoneyAccount.DoesNotExist:
            raise HttpError(400, "Code de confirmation requis (4 chiffres)")
    
    account, _created = MobileMoneyAccount.objects.update_or_create(
        patient=patient_profile,
        defaults=defaults,
    )
    return _serialize_mobile_money_account(account)
