"""API agenda / rendez-vous — personnel (secrétaire, admin, médecin)."""
from datetime import datetime
from typing import List, Optional

from django.shortcuts import get_object_or_404
from django.utils import timezone
from ninja import Router, Schema

from clinical.models import RendezVous, Medecin
from clinical.rdv_notifications import appliquer_action_rdv, notifier_rdv
from sghi.api_auth import require_staff, get_request_user, get_user_role

router = Router(tags=['Agenda'])


class RdvOut(Schema):
    id: int
    patient: str
    patient_id: int
    medecin: str
    medecin_id: int
    specialite: str
    date_heure: datetime
    statut: str
    motif: str
    priorite: int = 0
    group_key: str = ''


class DecalerRdvIn(Schema):
    date_heure: datetime


def _get_rdv_priority(r: RendezVous) -> int:
    priorities = {
        'CONFIRME': 1,
        'DEMANDE': 2,
        'TERMINE': 3,
        'ANNULE': 4,
    }
    return priorities.get(r.statut, 10)


def _serialize(r: RendezVous) -> dict:
    return {
        'id': r.id,
        'patient': f'{r.patient.nom} {r.patient.prenom}',
        'patient_id': r.patient_id,
        'medecin': f"Dr {r.medecin.user.last_name} {r.medecin.user.first_name}".strip(),
        'medecin_id': r.medecin_id,
        'specialite': r.medecin.specialite,
        'date_heure': r.date_heure,
        'statut': r.statut,
        'motif': r.motif or '',
        'priorite': _get_rdv_priority(r),
        'group_key': f"{r.medecin_id}-{r.date_heure.strftime('%Y%m%d%H')}",
    }


@router.get('/rendez-vous', response=List[RdvOut])
def list_rendez_vous_staff(
    request,
    statut: Optional[str] = None,
    group_by_medecin: bool = False,
):
    _, st, body = require_staff(request)
    if st:
        return st, body
    qs = RendezVous.objects.select_related('patient', 'medecin__user')
    user = get_request_user(request)
    if user and get_user_role(user) == 'MEDECIN':
        med = Medecin.objects.filter(user=user).first()
        if med:
            qs = qs.filter(medecin=med)
    if statut:
        qs = qs.filter(statut=statut)
    rdvs = list(qs)
    rdvs.sort(key=lambda r: (_get_rdv_priority(r), r.date_heure))
    if group_by_medecin:
        rdvs.sort(key=lambda r: (r.medecin_id, _get_rdv_priority(r), r.date_heure))
    return [_serialize(r) for r in rdvs]


def _do_action(request, rdv_id: int, action: str, nouvelle_date=None):
    _, st, body = require_staff(request)
    if st:
        return st, body
    rdv = get_object_or_404(RendezVous.objects.select_related('patient', 'medecin__user'), id=rdv_id)
    try:
        appliquer_action_rdv(rdv, action, nouvelle_date=nouvelle_date)
    except ValueError as e:
        return 400, {'success': False, 'error': str(e)}
    rdv.refresh_from_db()
    return {'success': True, 'message': f'RDV {action}', 'rdv': _serialize(rdv)}


@router.post('/rendez-vous/{rdv_id}/confirmer')
def confirmer_rdv(request, rdv_id: int):
    return _do_action(request, rdv_id, 'confirmer')


@router.post('/rendez-vous/{rdv_id}/annuler')
def annuler_rdv(request, rdv_id: int):
    return _do_action(request, rdv_id, 'annuler')


@router.post('/rendez-vous/{rdv_id}/attente')
def mettre_en_attente_rdv(request, rdv_id: int):
    return _do_action(request, rdv_id, 'attente')


@router.post('/rendez-vous/{rdv_id}/terminer')
def terminer_rdv(request, rdv_id: int):
    return _do_action(request, rdv_id, 'terminer')


@router.post('/rendez-vous/{rdv_id}/decaler')
def decaler_rdv(request, rdv_id: int, payload: DecalerRdvIn):
    dt = payload.date_heure
    if timezone.is_naive(dt):
        dt = timezone.make_aware(dt)
    return _do_action(request, rdv_id, 'decaler', nouvelle_date=dt)
