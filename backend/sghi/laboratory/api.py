from ninja import Router, Schema
from datetime import datetime
from typing import List, Optional
import csv
import io
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from django.db import transaction, IntegrityError
from django.db.models import Q
from ninja.errors import HttpError
from .models import Examen, TypeExamen, ResultatExamen
from clinical.models import Patient, Medecin

router = Router()

# ========== SCHÉMAS ==========

class TypeExamenOut(Schema):
    id: int
    nom: str
    code: str
    prix: float
    delai_resultat_heures: int

class TypeExamenIn(Schema):
    nom: str
    code: str
    prix: float
    delai_resultat_heures: int = 24

class ExamenIn(Schema):
    patient_id: int
    medecin_id: int
    type_examen_id: int
    hospitalisation_id: Optional[int] = None
    ordonnance_externe: bool = False

class ExamenOut(Schema):
    id: int
    patient: str
    patient_id: int
    medecin: str
    type_examen: str
    statut: str
    date_prescription: datetime
    ordonnance_externe: bool

class ExamenValidationOut(ExamenOut):
    urgent: bool = False
    resultat_apercu: str = ""

class ResultatIn(Schema):
    resultat: str
    valeurs: dict = {}
    commentaire: str = ""

class ResultatOut(Schema):
    id: int
    examen_id: int
    resultat: str
    valeurs: dict
    commentaire: str
    date_validation: datetime

class StatutUpdateIn(Schema):
    statut: str

from sghi.api_guards import guard_lab_staff, guard_patient_or_lab_staff  # noqa: E402
from sghi.api_auth import get_request_user, get_user_role  # noqa: E402
from sghi.pagination import paginate_queryset  # noqa: E402


# ========== ENDPOINTS ==========
@router.get("/types", response=List[TypeExamenOut])
def get_types_examen(request):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    types = TypeExamen.objects.all()
    return [{
        "id": t.id,
        "nom": t.nom,
        "code": t.code,
        "prix": float(t.prix),
        "delai_resultat_heures": t.delai_resultat_heures
    } for t in types]

@router.post("/types")
def create_type_examen(request, payload: TypeExamenIn):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    nom = (payload.nom or '').strip()
    code = (payload.code or '').strip().upper()
    if not nom or not code:
        return 400, {"success": False, "error": "Le nom et le code sont obligatoires."}
    try:
        type_exam = TypeExamen.objects.create(
            nom=nom,
            code=code,
            prix=payload.prix,
            delai_resultat_heures=payload.delai_resultat_heures,
        )
    except IntegrityError:
        return 400, {"success": False, "error": f"Le code « {code} » est déjà utilisé."}
    return {"id": type_exam.id, "success": True}

@router.get("/examens/export")
def export_examens(
    request,
    patient_id: Optional[int] = None,
    statut: Optional[str] = None,
    type_examen_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examens = Examen.objects.select_related('patient', 'medecin', 'type_examen')
    if patient_id:
        examens = examens.filter(patient_id=patient_id)
    if statut:
        examens = examens.filter(statut=statut)
    if type_examen_id:
        examens = examens.filter(type_examen_id=type_examen_id)

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow([
        'ID', 'Patient', 'Medecin', 'Type examen', 'Statut', 'Date prescription', 'Ordonnance externe',
    ])
    examens = examens.order_by('-date_prescription')
    page_data = paginate_queryset(examens, page=page, page_size=page_size)
    for e in page_data['items']:
        writer.writerow([
            e.id,
            f'{e.patient.nom} {e.patient.prenom}',
            f'Dr {e.medecin.user.last_name}',
            e.type_examen.nom,
            e.statut,
            e.date_prescription.isoformat() if e.date_prescription else '',
            'Oui' if e.ordonnance_externe else 'Non',
        ])

    filename = f"lab_examens_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type='text/csv; charset=utf-8')
    response['Content-Disposition'] = f'attachment; filename="{filename}"'
    return response

@router.get("/examens")
def get_examens(request, patient_id: Optional[int] = None, page: int = 1, page_size: int = 25):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examens = Examen.objects.select_related('patient', 'medecin', 'type_examen').order_by('-date_prescription')
    if patient_id:
        examens = examens.filter(patient_id=patient_id)

    p = paginate_queryset(examens, page, page_size)
    p["items"] = [{
        "id": e.id,
        "patient": f"{e.patient.nom} {e.patient.prenom}",
        "patient_id": e.patient.id,
        "medecin": f"Dr {e.medecin.user.last_name}",
        "type_examen": e.type_examen.nom,
        "statut": e.statut,
        "date_prescription": e.date_prescription.isoformat(),
        "ordonnance_externe": e.ordonnance_externe,
    } for e in p["items"]]
    return p


@router.get("/examens/stats")
def get_examens_stats(request):
    """Statistiques globales des examens (à valider, en attente, validés, taux),
    calculées côté base de données — utilisé par BiologisteHub.vue, évite de
    charger tous les examens côté client juste pour ces chiffres."""
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body

    qs = Examen.objects.all()
    total = qs.count()
    a_valider_biologiste = qs.filter(
        Q(statut='VALIDE')
        | Q(statut='ANALYSE', resultat__isnull=False, resultat__verrouille=False)
    ).count()
    a_valider_labo = qs.filter(statut__in=['PRESCRIT', 'EN_COURS', 'AFFECTE']).count()
    valides = qs.filter(statut__in=['VALIDE', 'PUBLIE']).count()
    taux = round((valides / total) * 100) if total else 0
    return {
        "total": total,
        "a_valider": a_valider_biologiste,
        "a_valider_biologiste": a_valider_biologiste,
        "a_valider_labo": a_valider_labo,
        "en_attente": a_valider_labo,
        "valides": valides,
        "taux": taux,
    }


@router.get("/examens/a-valider", response=List[ExamenValidationOut])
def get_examens_a_valider(request):
    """Examens avec résultat saisi, en attente de validation biologiste."""
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examens = (
        Examen.objects.filter(
            Q(statut='VALIDE')
            | Q(statut='ANALYSE', resultat__isnull=False, resultat__verrouille=False)
        )
        .select_related('patient', 'medecin__user', 'type_examen')
        .prefetch_related('resultat')
        .order_by('-urgent_priority', 'date_prescription')
    )
    items = []
    for e in examens:
        res = getattr(e, 'resultat', None)
        apercu = (res.resultat[:120] + '…') if res and len(res.resultat) > 120 else (res.resultat if res else '')
        items.append({
            "id": e.id,
            "patient": f"{e.patient.nom} {e.patient.prenom}",
            "patient_id": e.patient.id,
            "medecin": f"Dr {e.medecin.user.last_name}",
            "type_examen": e.type_examen.nom,
            "statut": e.statut,
            "date_prescription": e.date_prescription,
            "ordonnance_externe": e.ordonnance_externe,
            "urgent": e.urgent_priority > 0,
            "resultat_apercu": apercu,
        })
    return items


@router.get("/examens/en-attente", response=List[ExamenOut])
def get_examens_en_attente(request):
    """Liste des examens en attente de résultat (laborantin)."""
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examens = Examen.objects.filter(statut__in=['PRESCRIT', 'EN_COURS', 'AFFECTE']).select_related('patient', 'type_examen')
    return [{
        "id": e.id,
        "patient": f"{e.patient.nom} {e.patient.prenom}",
        "patient_id": e.patient.id,
        "medecin": f"Dr {e.medecin.user.last_name}",
        "type_examen": e.type_examen.nom,
        "statut": e.statut,
        "date_prescription": e.date_prescription,
        "ordonnance_externe": e.ordonnance_externe
    } for e in examens]


@router.get("/examens/{examen_id}", response=ExamenOut)
def get_examen(request, examen_id: int):
    e = get_object_or_404(Examen, id=examen_id)
    _, st, body = guard_patient_or_lab_staff(request, e.patient_id)
    if st:
        return st, body
    return {
        "id": e.id,
        "patient": f"{e.patient.nom} {e.patient.prenom}",
        "patient_id": e.patient.id,
        "medecin": f"Dr {e.medecin.user.last_name}",
        "type_examen": e.type_examen.nom,
        "statut": e.statut,
        "date_prescription": e.date_prescription,
        "ordonnance_externe": e.ordonnance_externe
    }

@router.post("/examens")
@transaction.atomic
def create_examen(request, payload: ExamenIn):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    patient = get_object_or_404(Patient, id=payload.patient_id)
    medecin = get_object_or_404(Medecin, id=payload.medecin_id)
    type_examen = get_object_or_404(TypeExamen, id=payload.type_examen_id)

    examen = Examen.objects.create(
        patient=patient,
        medecin=medecin,
        type_examen=type_examen,
        ordonnance_externe=payload.ordonnance_externe,
    )

    return {
        "id": examen.id,
        "success": True,
        "message": "Examen prescrit avec succès",
    }

@router.get("/examens/patient/{patient_id}", response=List[ExamenOut])
def get_examens_by_patient(request, patient_id: int):
    _, st, body = guard_patient_or_lab_staff(request, patient_id)
    if st:
        return st, body
    examens = Examen.objects.filter(patient_id=patient_id).select_related('type_examen')
    return [{
        "id": e.id,
        "patient": f"{e.patient.nom} {e.patient.prenom}",
        "patient_id": e.patient.id,
        "medecin": f"Dr {e.medecin.user.last_name}",
        "type_examen": e.type_examen.nom,
        "statut": e.statut,
        "date_prescription": e.date_prescription,
        "ordonnance_externe": e.ordonnance_externe
    } for e in examens]

@router.post("/examens/{examen_id}/affectation")
def affecter_examen(request, examen_id: int):
    from sghi.api_auth import require_staff, get_request_user
    _, st, body = require_staff(request)
    if st:
        return st, body
    examen = get_object_or_404(Examen, id=examen_id)
    examen.statut = 'AFFECTE'
    examen.date_affectation = datetime.now()
    examen.laborantin_affecte = get_request_user(request)
    examen.save()
    return {"success": True, "statut": examen.statut}

@router.post("/examens/{examen_id}/prelevement")
def add_prelevement(request, examen_id: int):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examen = get_object_or_404(Examen, id=examen_id)
    examen.statut = 'EN_COURS'
    examen.date_prelevement = datetime.now()
    examen.save()
    return {"success": True, "statut": examen.statut}

@router.post("/examens/{examen_id}/resultats", response=ResultatOut)
@transaction.atomic
def add_resultat(request, examen_id: int, payload: ResultatIn):
    from sghi.api_auth import get_request_user, get_user_role
    from django.utils import timezone
    from datetime import timedelta

    user = get_request_user(request)
    role = get_user_role(user)
    if role not in ('LABORANTIN', 'BIOLOGISTE', 'ADMIN', 'SUPER_ADMIN') and not user.is_superuser:
        raise HttpError(403, "Non autorisé")

    examen = get_object_or_404(Examen, id=examen_id)
    if hasattr(examen, 'resultat') and examen.resultat.verrouille:
        raise HttpError(400, "Résultat verrouillé — modification impossible.")

    now = timezone.now()
    if not examen.tat_started_at:
        examen.tat_started_at = now

    deadline = now
    if examen.type_examen_id:
        deadline = examen.date_prescription + timedelta(hours=examen.type_examen.delai_resultat_heures)

    urgent_priority = 0
    if deadline and now > deadline:
        urgent_priority = 2
    else:
        if deadline and now > deadline - timedelta(hours=2):
            urgent_priority = 1

    resultat, _ = ResultatExamen.objects.update_or_create(
        examen=examen,
        defaults={
            'resultat': payload.resultat,
            'valeurs': payload.valeurs,
            'commentaire': payload.commentaire,
            'qc_status': 'PENDING',
            'validation_deadline': deadline,
        },
    )

    examen.urgent_priority = urgent_priority
    examen.statut = 'ANALYSE'
    examen.save(update_fields=['statut', 'tat_started_at', 'urgent_priority'])

    return {
        "id": resultat.id,
        "examen_id": examen.id,
        "resultat": resultat.resultat,
        "valeurs": resultat.valeurs,
        "commentaire": resultat.commentaire,
        "date_validation": resultat.date_validation,
    }

@router.post("/examens/{examen_id}/valider-biologiste")
@transaction.atomic
def valider_biologiste(request, examen_id: int):
    from sghi.api_auth import get_request_user, get_user_role
    from django.utils import timezone

    user = get_request_user(request)
    role = get_user_role(user)
    if role not in ('BIOLOGISTE', 'ADMIN', 'SUPER_ADMIN') and not user.is_superuser:
        raise HttpError(403, "Validation réservée au biologiste")

    examen = get_object_or_404(Examen, id=examen_id)
    if examen.statut != 'ANALYSE':
        raise HttpError(400, "Cet examen n'est pas prêt pour la validation biologique.")

    resultat = ResultatExamen.objects.filter(examen=examen).first()
    if not resultat:
        raise HttpError(400, "Aucun résultat saisi — le laborantin doit d'abord enregistrer l'analyse.")
    if resultat.verrouille:
        raise HttpError(400, "Ce résultat a déjà été validé.")

    resultat.valider_biologiste(user)
    examen.statut = 'VALIDE'
    examen.date_resultat = timezone.now()
    examen.save(update_fields=['statut', 'date_resultat'])
    return {"success": True, "statut": examen.statut}

@router.post("/examens/{examen_id}/publier")
def publier_examen(request, examen_id: int):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examen = get_object_or_404(Examen, id=examen_id)
    if examen.statut != 'VALIDE':
        raise HttpError(400, "Validation biologiste requise avant publication.")
    examen.statut = 'PUBLIE'
    examen.save(update_fields=['statut'])
    if examen.patient.email:
        from sghi.security import envoyer_notification_patient
        envoyer_notification_patient(
            examen.patient.email,
            'Résultats de laboratoire disponibles',
            f'Vos résultats pour {examen.type_examen.nom} sont disponibles sur votre espace SGHI.',
        )
    return {"success": True}

@router.post("/examens/{examen_id}/resultats_legacy", response=ResultatOut)
@transaction.atomic
def add_resultat_legacy(request, examen_id: int, payload: ResultatIn):
    """Ajouter les résultats d'un examen"""
    examen = get_object_or_404(Examen, id=examen_id)
    
    if not request.user.is_staff and not hasattr(request.user, 'role'):
        from ninja.errors import HttpError
        raise HttpError(403, "Non autorisé")
    
    resultat = ResultatExamen.objects.create(
        examen=examen,
        resultat=payload.resultat,
        valeurs=payload.valeurs,
        commentaire=payload.commentaire
    )
    
    examen.statut = 'VALIDE'
    examen.date_resultat = datetime.now()
    examen.save()
    
    if examen.patient.email:
        from sghi.security import envoyer_notification_patient
        envoyer_notification_patient(
            examen.patient.email,
            'Résultats de laboratoire disponibles',
            f'Vos résultats pour {examen.type_examen.nom} sont disponibles sur votre espace SGHI.',
        )
    
    return {
        "id": resultat.id,
        "examen_id": examen.id,
        "resultat": resultat.resultat,
        "valeurs": resultat.valeurs,
        "commentaire": resultat.commentaire,
        "date_validation": resultat.date_validation
    }

@router.get("/examens/{examen_id}/resultats", response=ResultatOut)
def get_resultat(request, examen_id: int):
    examen = get_object_or_404(Examen, id=examen_id)
    _, st, body = guard_patient_or_lab_staff(request, examen.patient_id)
    if st:
        return st, body
    user = get_request_user(request)
    role = get_user_role(user)
    if role == 'PATIENT' and examen.statut != 'PUBLIE':
        raise HttpError(403, "Résultats non encore publiés")
    resultat = ResultatExamen.objects.filter(examen=examen).first()
    if not resultat:
        raise HttpError(404, "Aucun résultat enregistré pour cet examen.")
    
    return {
        "id": resultat.id,
        "examen_id": examen.id,
        "resultat": resultat.resultat,
        "valeurs": resultat.valeurs,
        "commentaire": resultat.commentaire,
        "date_validation": resultat.date_validation
    }

@router.get("/examens/{examen_id}/pdf")
def download_resultat_pdf(request, examen_id: int):
    from django.http import HttpResponse
    from clinical.models import ParametresSite
    examen = get_object_or_404(Examen.objects.select_related('patient', 'type_examen'), id=examen_id)
    _, st, body = guard_patient_or_lab_staff(request, examen.patient_id)
    if st:
        return st, body
    user = get_request_user(request)
    if get_user_role(user) == 'PATIENT' and examen.statut != 'PUBLIE':
        return HttpResponse('Résultats non publiés', status=403)
    resultat = ResultatExamen.objects.filter(examen=examen).first()
    site = ParametresSite.get_instance()
    html = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>Résultat {examen.id}</title></head>
    <body style="font-family:Arial;padding:24px">
    <h1>{site.nom_site}</h1><h2>Compte-rendu — {examen.type_examen.nom}</h2>
    <p><b>Patient :</b> {examen.patient.nom} {examen.patient.prenom}</p>
    <p><b>Date :</b> {examen.date_resultat or examen.date_prescription}</p>
    <hr/><pre style="white-space:pre-wrap">{resultat.resultat if resultat else 'En attente'}</pre>
    <p style="font-size:10px;color:gray">Document signé électroniquement — SGHL LIS</p>
    </body></html>"""
    return HttpResponse(html, content_type='text/html; charset=utf-8')

@router.put("/examens/{examen_id}/statut")
def update_statut(request, examen_id: int, payload: StatutUpdateIn):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    examen = get_object_or_404(Examen, id=examen_id)
    nouveau_statut = payload.statut
    
    if nouveau_statut in ['PRESCRIT', 'EN_COURS', 'ANALYSE', 'VALIDE', 'PUBLIE']:
        examen.statut = nouveau_statut
        examen.save()
        return {"success": True, "statut": examen.statut}
    
    return {"success": False, "error": "Statut invalide"}

@router.get("/resultats/export")
def export_resultats(
    request,
    patient_id: Optional[int] = None,
    type_examen_id: Optional[int] = None,
    page: int = 1,
    page_size: int = 25,
):
    _, st, body = guard_lab_staff(request)
    if st:
        return st, body
    
    resultats = ResultatExamen.objects.select_related(
        'examen__patient', 'examen__medecin', 'examen__type_examen', 
        'valide_par', 'biologiste_validateur'
    )
    
    if patient_id:
        resultats = resultats.filter(examen__patient_id=patient_id)
    if type_examen_id:
        resultats = resultats.filter(examen__type_examen_id=type_examen_id)
    
    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow([
        'ID', 'Patient', 'Médecin', 'Type Examen', 'Résultat', 'Commentaire',
        'Statut QC', 'Validé Par', 'Biologiste', 'Date Validation', 'Verrouillé'
    ])
    
    resultats = resultats.order_by('-date_validation')
    start = (page - 1) * page_size
    end = start + page_size
    for r in resultats[start:end]:
        writer.writerow([
            r.id,
            f'{r.examen.patient.nom} {r.examen.patient.prenom}',
            f'Dr {r.examen.medecin.user.last_name}' if r.examen.medecin else '',
            r.examen.type_examen.nom,
            r.resultat,
            r.commentaire,
            r.qc_status,
            f'Dr {r.valide_par.user.last_name}' if r.valide_par else '',
            r.biologiste_validateur.username if r.biologiste_validateur else '',
            r.date_validation.isoformat() if r.date_validation else '',
            'Oui' if r.verrouille else 'Non',
        ])
    
    filename = f"lab_resultats_export_p{page}_ps{page_size}.csv"
    response = HttpResponse(output.getvalue(), content_type='text/csv; charset=utf-8')
    response['Content-Disposition'] = f'attachment; filename="{filename}"'
    return response