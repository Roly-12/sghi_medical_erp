"""API infirmerie — constantes vitales, plans de soins."""
from datetime import timedelta
from typing import Optional

from django.shortcuts import get_object_or_404
from django.utils import timezone
from ninja import Router, Schema

from clinical.models import PlanSoin, AdministrationSoin, ConstanteVitale
from clinical.services import audit_metier, detecter_doses_omises
from sghi.api_auth import require_staff, get_request_user, get_user_role

router = Router(tags=['Infirmerie'])


class ConstanteIn(Schema):
    patient_id: int
    hospitalisation_id: Optional[int] = None
    tension_systolique: Optional[int] = None
    tension_diastolique: Optional[int] = None
    frequence_cardiaque: Optional[int] = None
    frequence_respiratoire: Optional[int] = None
    temperature: Optional[float] = None
    spo2: Optional[int] = None
    glycemie: Optional[float] = None
    poids: Optional[float] = None
    notes: str = ''


class PlanSoinIn(Schema):
    patient_id: int
    hospitalisation_id: int
    prescription_id: Optional[int] = None
    libelle: str
    frequence_heures: int = 8


@router.post('/constantes')
def saisir_constantes(request, payload: ConstanteIn):
    user = get_request_user(request)
    role = get_user_role(user)
    if role not in ('INFIRMIER', 'MEDECIN', 'ADMIN', 'SUPER_ADMIN') and not user.is_superuser:
        return 403, {'success': False, 'error': 'Réservé infirmerie'}
    c = ConstanteVitale.objects.create(
        patient_id=payload.patient_id,
        hospitalisation_id=payload.hospitalisation_id,
        infirmier=user,
        tension_systolique=payload.tension_systolique,
        tension_diastolique=payload.tension_diastolique,
        frequence_cardiaque=payload.frequence_cardiaque,
        frequence_respiratoire=payload.frequence_respiratoire,
        temperature=payload.temperature,
        spo2=payload.spo2,
        glycemie=payload.glycemie,
        poids=payload.poids,
        notes=payload.notes,
    )
    audit_metier(user, 'CONSTANTES', 'ConstanteVitale', c.id)
    return {'id': c.id, 'success': True}


@router.get('/constantes/patient/{patient_id}')
def historique_constantes(request, patient_id: int):
    qs = ConstanteVitale.objects.filter(patient_id=patient_id).order_by('-date_mesure')[:50]
    return [{
        'id': c.id,
        'date': c.date_mesure.isoformat(),
        'ta': f"{c.tension_systolique}/{c.tension_diastolique}" if c.tension_systolique else None,
        'fc': c.frequence_cardiaque,
        'fr': c.frequence_respiratoire,
        'temp': float(c.temperature) if c.temperature else None,
        'spo2': c.spo2,
        'glycemie': float(c.glycemie) if c.glycemie else None,
        'poids': float(c.poids) if c.poids else None,
    } for c in qs]


@router.get('/constantes/patient/{patient_id}/tendances')
def tendances_constantes(request, patient_id: int):
    qs = ConstanteVitale.objects.filter(patient_id=patient_id).order_by('date_mesure')[:30]
    return {
        'labels': [c.date_mesure.strftime('%d/%m %H:%M') for c in qs],
        'fc': [c.frequence_cardiaque for c in qs],
        'ta_sys': [c.tension_systolique for c in qs],
        'temp': [float(c.temperature) if c.temperature else None for c in qs],
        'spo2': [c.spo2 for c in qs],
    }


@router.post('/plans-soin')
def creer_plan_soin(request, payload: PlanSoinIn):
    _, st, body = require_staff(request)
    if st:
        return st, body
    plan = PlanSoin.objects.create(
        patient_id=payload.patient_id,
        hospitalisation_id=payload.hospitalisation_id,
        prescription_id=payload.prescription_id,
        libelle=payload.libelle,
        frequence_heures=payload.frequence_heures,
        prochaine_dose=timezone.now() + timedelta(hours=payload.frequence_heures),
    )
    AdministrationSoin.objects.create(plan_soin=plan, date_prevue=timezone.now())
    return {'id': plan.id, 'success': True}


@router.post('/plans-soin/{plan_id}/administrer')
def administrer_soin(request, plan_id: int):
    user = get_request_user(request)
    plan = get_object_or_404(PlanSoin, id=plan_id)
    adm = plan.administrations.filter(statut='PREVU').order_by('date_prevue').first()
    if adm:
        adm.statut = 'FAIT'
        adm.date_reelle = timezone.now()
        adm.infirmier = user
        adm.save()
    plan.prochaine_dose = timezone.now() + timedelta(hours=plan.frequence_heures)
    plan.save(update_fields=['prochaine_dose'])
    AdministrationSoin.objects.create(plan_soin=plan, date_prevue=plan.prochaine_dose)
    return {'success': True}


@router.get('/plans-soin/patient/{patient_id}')
def plans_soin_patient(request, patient_id: int):
    """Plans de soins actifs — staff ou patient propriétaire."""
    from sghi.api_auth import require_auth, get_user_role
    user, st, body = require_auth(request)
    if st:
        return st, body
    role = get_user_role(user)
    if role == 'PATIENT':
        profile = getattr(user, 'patient_profile', None)
        if not profile or profile.id != patient_id:
            return 403, {'success': False, 'error': 'Accès refusé'}
    qs = PlanSoin.objects.filter(patient_id=patient_id, statut='ACTIF').select_related('hospitalisation')
    return [{
        'id': p.id,
        'libelle': p.libelle,
        'frequence_heures': p.frequence_heures,
        'prochaine_dose': p.prochaine_dose.isoformat() if p.prochaine_dose else None,
        'statut': p.statut,
        'hospitalisation_id': p.hospitalisation_id,
    } for p in qs]


@router.get('/alertes/doses-omises')
def alertes_doses_omises(request):
    detecter_doses_omises()
    omises = AdministrationSoin.objects.filter(statut='OMIS').select_related('plan_soin__patient')[:20]
    return [{
        'patient': str(o.plan_soin.patient),
        'libelle': o.plan_soin.libelle,
        'date_prevue': o.date_prevue.isoformat(),
    } for o in omises]
