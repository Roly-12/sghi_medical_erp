from datetime import datetime
from typing import List, Optional

from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from ninja import Router, Schema

from clinical.models import Service
from sghi.api_guards import guard_rh
from .models import Personnel, PlanningGarde

router = Router()


class PersonnelIn(Schema):
    user_id: int
    service_id: Optional[int] = None
    poste: str
    telephone: str = ''
    est_chef_equipe: bool = False


class PersonnelOut(Schema):
    id: int
    username: str
    nom: str
    poste: str
    service: Optional[str]
    est_chef_equipe: bool
    est_actif: bool


class GardeIn(Schema):
    personnel_id: int
    service_id: int
    date_debut: datetime
    date_fin: datetime
    notes: str = ''


class GardeOut(Schema):
    id: int
    personnel: str
    service: str
    date_debut: datetime
    date_fin: datetime
    notes: str


@router.get('/personnel')
def list_personnel(request, page: int = 1, page_size: int = 25):
    _, st, body = guard_rh(request)
    if st:
        return st, body
    from sghi.pagination import paginate_queryset
    qs = Personnel.objects.filter(est_actif=True).select_related('user', 'service').order_by('user__last_name')
    p = paginate_queryset(qs, page, page_size)
    p['items'] = [{
        'id': x.id,
        'username': x.user.username,
        'nom': x.user.get_full_name() or x.user.username,
        'poste': x.poste,
        'service': x.service.nom if x.service else None,
        'est_chef_equipe': x.est_chef_equipe,
        'est_actif': x.est_actif,
    } for x in p['items']]
    return p


@router.post('/personnel')
def create_personnel(request, payload: PersonnelIn):
    _, st, body = guard_rh(request)
    if st:
        return st, body
    user = get_object_or_404(User, id=payload.user_id)
    service = None
    if payload.service_id:
        service = get_object_or_404(Service, id=payload.service_id)
    p, _ = Personnel.objects.update_or_create(
        user=user,
        defaults={
            'service': service,
            'poste': payload.poste,
            'telephone': payload.telephone,
            'est_chef_equipe': payload.est_chef_equipe,
            'est_actif': True,
        },
    )
    return {'id': p.id, 'success': True}


@router.get('/planning')
def list_planning(request, service_id: Optional[int] = None, page: int = 1, page_size: int = 25):
    _, st, body = guard_rh(request)
    if st:
        return st, body
    from sghi.pagination import paginate_queryset
    qs = PlanningGarde.objects.select_related('personnel__user', 'service').order_by('-date_debut')
    if service_id:
        qs = qs.filter(service_id=service_id)
    p = paginate_queryset(qs, page, page_size)
    p['items'] = [{
        'id': g.id,
        'personnel': g.personnel.user.get_full_name() or g.personnel.user.username,
        'service': g.service.nom,
        'date_debut': g.date_debut,
        'date_fin': g.date_fin,
        'notes': g.notes,
    } for g in p['items']]
    return p


@router.post('/planning')
def create_garde(request, payload: GardeIn):
    _, st, body = guard_rh(request)
    if st:
        return st, body
    personnel = get_object_or_404(Personnel, id=payload.personnel_id)
    service = get_object_or_404(Service, id=payload.service_id)
    g = PlanningGarde.objects.create(
        personnel=personnel,
        service=service,
        date_debut=payload.date_debut,
        date_fin=payload.date_fin,
        notes=payload.notes,
    )
    return {'id': g.id, 'success': True}
