from datetime import datetime

from ninja import Router, Schema
from django.shortcuts import get_object_or_404
from typing import Optional
from sghi.api_auth import require_auth, get_patient_profile, get_user_role
from .models import MobileMoneyAccount, Patient

router = Router()

class MobileMoneyAccountIn(Schema):
    nom_du_compte: str
    numero_paiement: str
    code_confirmation: str

class MobileMoneyAccountOut(Schema):
    id: int
    nom_du_compte: str
    numero_paiement: str
    created_at: datetime
    updated_at: datetime

@router.get("/patient/mobile-money-account", response=Optional[MobileMoneyAccountOut])
def get_patient_mobile_money_account(request):
    user, status, body = require_auth(request)
    if status:
        return status, body
    
    patient_profile = get_patient_profile(user)
    if not patient_profile:
        return 403, {"success": False, "error": "Patient profile not found."}
    
    try:
        account = MobileMoneyAccount.objects.get(patient=patient_profile)
        return account
    except MobileMoneyAccount.DoesNotExist:
        return None

@router.post("/patient/mobile-money-account", response=MobileMoneyAccountOut)
def create_or_update_patient_mobile_money_account(request, payload: MobileMoneyAccountIn):
    user, status, body = require_auth(request)
    if status:
        return status, body
    
    patient_profile = get_patient_profile(user)
    if not patient_profile:
        return 403, {"success": False, "error": "Patient profile not found."}
    
    account, created = MobileMoneyAccount.objects.update_or_create(
        patient=patient_profile,
        defaults={
            "nom_du_compte": payload.nom_du_compte,
            "numero_paiement": payload.numero_paiement,
            "code_confirmation": payload.code_confirmation,
        }
    )
    return account
