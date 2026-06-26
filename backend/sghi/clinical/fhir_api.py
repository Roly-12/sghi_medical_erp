"""Stub interopérabilité HL7 FHIR R4 (CdC §6)."""
from ninja import Router

router = Router(tags=['FHIR'])


@router.get('/metadata', auth=None)
def capability_statement(request):
    return {
        'resourceType': 'CapabilityStatement',
        'status': 'active',
        'date': '2026-06-02',
        'kind': 'instance',
        'software': {'name': 'SGHI Medical ERP', 'version': '1.0.0'},
        'fhirVersion': '4.0.1',
        'format': ['json'],
        'rest': [{
            'mode': 'server',
            'resource': [
                {'type': 'Patient', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
                {'type': 'Observation', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
                {'type': 'Encounter', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
                {'type': 'Practitioner', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
                {'type': 'Appointment', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
                {'type': 'ServiceRequest', 'interaction': [{'code': 'read'}, {'code': 'search-type'}]},
            ],
        }],
    }


@router.get('/Patient')
def fhir_search_patient(request, identifier: str = None, name: str = None):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Patient
    qs = Patient.objects.all()
    if identifier:
        qs = qs.filter(uuid=identifier) | qs.filter(telephone=identifier)
    if name:
        qs = qs.filter(nom__icontains=name) | qs.filter(prenom__icontains=name)
    entries = []
    for p in qs[:25]:
        entries.append({
            'resource': {
                'resourceType': 'Patient',
                'id': str(p.id),
                'identifier': [{'system': 'urn:sghi:patient', 'value': str(p.uuid)}],
                'name': [{'family': p.nom, 'given': [p.prenom]}],
                'telecom': [{'system': 'phone', 'value': p.telephone}],
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}


@router.get('/Patient/{patient_id}')
def fhir_read_patient(request, patient_id: int):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Patient
    from django.shortcuts import get_object_or_404
    p = get_object_or_404(Patient, id=patient_id)
    return {
        'resourceType': 'Patient',
        'id': str(p.id),
        'identifier': [{'system': 'urn:sghi:patient', 'value': str(p.uuid)}],
        'name': [{'family': p.nom, 'given': [p.prenom]}],
        'birthDate': p.date_naissance.isoformat() if p.date_naissance else None,
        'telecom': [{'system': 'phone', 'value': p.telephone}, {'system': 'email', 'value': p.email or ''}],
    }


@router.get('/Observation')
def fhir_search_observation(request, patient: str = None):
    """Résultats labo publiés en FHIR Observation."""
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from laboratory.models import Examen, ResultatExamen
    qs = Examen.objects.filter(statut='PUBLIE').select_related('patient', 'type_examen')
    if patient:
        qs = qs.filter(patient_id=int(patient))
    entries = []
    for ex in qs[:50]:
        res = ResultatExamen.objects.filter(examen=ex).first()
        entries.append({
            'resource': {
                'resourceType': 'Observation',
                'id': str(ex.id),
                'status': 'final',
                'code': {'text': ex.type_examen.nom},
                'subject': {'reference': f'Patient/{ex.patient_id}'},
                'effectiveDateTime': ex.date_resultat.isoformat() if ex.date_resultat else ex.date_prescription.isoformat(),
                'valueString': res.resultat if res else '',
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}


@router.get('/Observation/{observation_id}')
def fhir_read_observation(request, observation_id: int):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from laboratory.models import Examen, ResultatExamen
    from django.shortcuts import get_object_or_404
    ex = get_object_or_404(Examen, id=observation_id, statut='PUBLIE')
    res = ResultatExamen.objects.filter(examen=ex).first()
    return {
        'resourceType': 'Observation',
        'id': str(ex.id),
        'status': 'final',
        'code': {'text': ex.type_examen.nom},
        'subject': {'reference': f'Patient/{ex.patient_id}'},
        'valueString': res.resultat if res else '',
    }


def _encounter_status(statut: str) -> str:
    return {'ACTIVE': 'in-progress', 'EN_ATTENTE': 'planned', 'SORTIE': 'finished', 'TRANSFERE': 'finished'}.get(statut, 'unknown')


@router.get('/Encounter')
def fhir_search_encounter(request, patient: str = None, status: str = None):
    """Hospitalisations actives / récentes en FHIR Encounter."""
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Hospitalisation
    qs = Hospitalisation.objects.select_related('patient', 'medecin_referent__user', 'lit').order_by('-date_entree')
    if patient:
        qs = qs.filter(patient_id=int(patient))
    if status:
        qs = qs.filter(statut=status.upper())
    entries = []
    for h in qs[:50]:
        dr = h.medecin_referent
        entries.append({
            'resource': {
                'resourceType': 'Encounter',
                'id': str(h.id),
                'status': _encounter_status(h.statut),
                'class': {'code': 'IMP', 'display': 'hospitalisation'},
                'subject': {'reference': f'Patient/{h.patient_id}'},
                'participant': [{
                    'individual': {'reference': f'Practitioner/{dr.id}', 'display': str(dr)},
                }],
                'period': {
                    'start': h.date_entree.isoformat(),
                    'end': h.date_sortie.isoformat() if h.date_sortie else None,
                },
                'location': [{'location': {'display': f'Lit {h.lit.numero}'}}],
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}


@router.get('/Encounter/{encounter_id}')
def fhir_read_encounter(request, encounter_id: int):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Hospitalisation
    from django.shortcuts import get_object_or_404
    h = get_object_or_404(Hospitalisation, id=encounter_id)
    dr = h.medecin_referent
    return {
        'resourceType': 'Encounter',
        'id': str(h.id),
        'status': _encounter_status(h.statut),
        'class': {'code': 'IMP', 'display': 'hospitalisation'},
        'subject': {'reference': f'Patient/{h.patient_id}'},
        'participant': [{'individual': {'reference': f'Practitioner/{dr.id}', 'display': str(dr)}}],
        'period': {
            'start': h.date_entree.isoformat(),
            'end': h.date_sortie.isoformat() if h.date_sortie else None,
        },
    }


@router.get('/Practitioner')
def fhir_search_practitioner(request, name: str = None):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Medecin
    qs = Medecin.objects.select_related('user').filter(user__is_active=True).exclude(est_visible_portail=False)
    if name:
        qs = qs.filter(user__last_name__icontains=name) | qs.filter(user__first_name__icontains=name)
    entries = []
    for m in qs[:25]:
        u = m.user
        entries.append({
            'resource': {
                'resourceType': 'Practitioner',
                'id': str(m.id),
                'name': [{'family': u.last_name, 'given': [u.first_name]}],
                'telecom': [{'system': 'phone', 'value': m.telephone}, {'system': 'email', 'value': m.email}],
                'qualification': [{'code': {'text': m.specialite}}],
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}


@router.get('/Practitioner/{practitioner_id}')
def fhir_read_practitioner(request, practitioner_id: int):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Medecin
    from django.shortcuts import get_object_or_404
    m = get_object_or_404(Medecin, id=practitioner_id)
    u = m.user
    return {
        'resourceType': 'Practitioner',
        'id': str(m.id),
        'name': [{'family': u.last_name, 'given': [u.first_name]}],
        'telecom': [{'system': 'phone', 'value': m.telephone}, {'system': 'email', 'value': m.email}],
        'qualification': [{'code': {'text': m.specialite}}],
    }


def _rdv_fhir_status(statut: str) -> str:
    return {
        'DEMANDE': 'pending',
        'CONFIRME': 'booked',
        'ANNULE': 'cancelled',
        'TERMINE': 'fulfilled',
    }.get(statut, 'proposed')


@router.get('/Appointment')
def fhir_search_appointment(request, patient: str = None, status: str = None):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import RendezVous
    qs = RendezVous.objects.select_related('patient', 'medecin__user').order_by('date_heure')
    if patient:
        qs = qs.filter(patient_id=int(patient))
    if status:
        qs = qs.filter(statut=status.upper())
    entries = []
    for r in qs[:50]:
        entries.append({
            'resource': {
                'resourceType': 'Appointment',
                'id': str(r.id),
                'status': _rdv_fhir_status(r.statut),
                'description': r.motif or 'Consultation',
                'start': r.date_heure.isoformat(),
                'participant': [
                    {'actor': {'reference': f'Patient/{r.patient_id}'}},
                    {'actor': {'reference': f'Practitioner/{r.medecin_id}'}},
                ],
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}


@router.get('/Appointment/{appointment_id}')
def fhir_read_appointment(request, appointment_id: int):
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import RendezVous
    from django.shortcuts import get_object_or_404
    r = get_object_or_404(RendezVous, id=appointment_id)
    return {
        'resourceType': 'Appointment',
        'id': str(r.id),
        'status': _rdv_fhir_status(r.statut),
        'description': r.motif or 'Consultation',
        'start': r.date_heure.isoformat(),
        'participant': [
            {'actor': {'reference': f'Patient/{r.patient_id}'}},
            {'actor': {'reference': f'Practitioner/{r.medecin_id}'}},
        ],
    }


@router.get('/ServiceRequest')
def fhir_search_service_request(request, patient: str = None):
    """Prescriptions hospitalières en FHIR ServiceRequest."""
    from sghi.api_auth import require_staff
    _, st, body = require_staff(request)
    if st:
        return st, body
    from clinical.models import Prescription
    qs = Prescription.objects.select_related('hospitalisation__patient', 'medecin__user')
    if patient:
        qs = qs.filter(hospitalisation__patient_id=int(patient))
    entries = []
    for p in qs[:50]:
        pat = p.hospitalisation.patient
        entries.append({
            'resource': {
                'resourceType': 'ServiceRequest',
                'id': str(p.id),
                'status': 'active' if p.statut not in ('ANNULEE', 'ADMINISTREE') else 'completed',
                'intent': 'order',
                'subject': {'reference': f'Patient/{pat.id}', 'display': f'{pat.nom} {pat.prenom}'},
                'requester': {'reference': f'Practitioner/{p.medecin_id}'},
                'note': [{'text': p.instructions or ''}],
            },
        })
    return {'resourceType': 'Bundle', 'type': 'searchset', 'total': len(entries), 'entry': entries}
