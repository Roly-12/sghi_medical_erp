"""API pour le dashboard du laborantin (Laboratory Technician)"""

from ninja import Router, Schema
from typing import List, Optional
from django.shortcuts import get_object_or_404
from django.db import transaction
from datetime import datetime, timedelta
from django.utils import timezone
from django.utils import timezone
from django.db.models import Q
from laboratory.models import Examen, ResultatExamen
from sghi.api_auth import require_roles, get_request_user

router = Router()


def _exam_type_name(exam) -> str:
    te = getattr(exam, 'type_examen', None)
    return te.nom if te else ''


def _sample_status_ui(statut: str) -> str:
    if statut == 'PRESCRIT':
        return 'DEMANDE'
    if statut in ('VALIDE', 'PUBLIE'):
        return 'TERMINE'
    return statut


def _resultat_text(exam) -> str:
    res = getattr(exam, 'resultat', None)
    if res is None:
        return 'En attente'
    return getattr(res, 'resultat', None) or 'En attente'


STATUS_QUERY_MAP = {
    'DEMANDE': ['DEMANDE', 'PRESCRIT'],
    'EN_COURS': ['EN_COURS'],
    'AFFECTE': ['AFFECTE'],
    'ANALYSE': ['ANALYSE'],
    'TERMINE': ['TERMINE', 'VALIDE', 'PUBLIE'],
}


# ========== SCHEMAS ==========

class LaborantinKPIsOut(Schema):
    total_orders: int
    pending_samples: int
    results_to_validate: int
    urgent_alerts: int
    tat_avg_minutes: float
    tat_24h_trend: List[dict]
    en_attente: Optional[int] = 0
    en_cours: Optional[int] = 0
    termines: Optional[int] = 0
    urgents: Optional[int] = 0


class UrgentValidationOut(Schema):
    patient_id: int
    patient_name: str
    priority: str
    elapsed_time_minutes: int
    test_value: str
    test_name: str


class LaboratoryOrderOut(Schema):
    order_id: int
    patient_name: str
    department: str
    assay: str
    status: str
    requested_by: str
    tat_minutes: int


class SampleOut(Schema):
    sample_id: int
    patient_name: str
    test_type: str
    priority: str
    status: str
    collection_date: str
    accession_number: str


class TechnicianWorkloadOut(Schema):
    technician_id: int
    technician_name: str
    assigned_samples: int
    completed_samples: int
    workload_percentage: float


class AssignSampleIn(Schema):
    technician_id: int


class ValidateSampleIn(Schema):
    resultat: str = ''
    valeurs: dict = {}


# ========== ENDPOINTS ==========

@router.get("/dashboard/kpis", response=LaborantinKPIsOut)
def get_laborantin_kpis(request):
    """Récupérer les KPIs du dashboard laborantin"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    now = timezone.now()
    today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)

    # Total orders today
    total_orders = Examen.objects.filter(date_prescription__gte=today_start).count()

    # Pending samples (not yet processed)
    pending_samples = Examen.objects.filter(
        statut__in=["DEMANDE", "PRESCRIT"], date_prescription__gte=today_start
    ).count()

    # Results to validate
    results_to_validate = Examen.objects.filter(
        statut="ANALYSE", date_prescription__gte=today_start
    ).count()

    # Urgent alerts
    urgent_alerts = Examen.objects.filter(
        statut__in=["URGENT", "STAT"], date_prescription__gte=today_start
    ).count()

    # En attente, en cours, terminés (pour LaborantinHub)
    en_attente = Examen.objects.filter(statut__in=["DEMANDE", "PRESCRIT"]).count()
    en_cours = Examen.objects.filter(statut__in=["EN_COURS", "AFFECTE", "ANALYSE"]).count()
    termines = Examen.objects.filter(statut__in=["VALIDE", "PUBLIE", "TERMINE"]).count()
    urgents = Examen.objects.filter(statut__in=["URGENT", "STAT"]).count()

    # Average TAT
    completed_exams = Examen.objects.filter(statut__in=["TERMINE", "VALIDE"])
    tat_avg = 0
    if completed_exams.exists():
        tat_values = []
        for exam in completed_exams:
            if exam.date_resultat:
                tat = (exam.date_resultat - exam.date_prescription).total_seconds() / 60
                tat_values.append(tat)
        if tat_values:
            tat_avg = sum(tat_values) / len(tat_values)

    # TAT 24h trend
    tat_24h_trend = []
    for i in range(24):
        hour_start = now - timedelta(hours=24 - i)
        hour_end = hour_start + timedelta(hours=1)
        hour_exams = Examen.objects.filter(
            statut__in=["TERMINE", "VALIDE"],
            date_prescription__gte=hour_start,
            date_prescription__lt=hour_end,
        )
        hour_tat = 0
        if hour_exams.exists():
            hour_tats = []
            for exam in hour_exams:
                if exam.date_resultat:
                    tat = (exam.date_resultat - exam.date_prescription).total_seconds() / 60
                    hour_tats.append(tat)
            if hour_tats:
                hour_tat = sum(hour_tats) / len(hour_tats)
        tat_24h_trend.append({"hour": hour_start.hour, "tat": hour_tat})

    return {
        "total_orders": total_orders,
        "pending_samples": pending_samples,
        "results_to_validate": results_to_validate,
        "urgent_alerts": urgent_alerts,
        "tat_avg_minutes": round(tat_avg, 2),
        "tat_24h_trend": tat_24h_trend,
        "en_attente": en_attente,
        "en_cours": en_cours,
        "termines": termines,
        "urgents": urgents,
    }


@router.get("/dashboard/urgent-validations", response=List[UrgentValidationOut])
def get_urgent_validations(request):
    """Récupérer les validations urgentes"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    now = timezone.now()
    urgent_exams = (
        Examen.objects.filter(
            Q(statut__in=["URGENT", "STAT", "DEMANDE", "PRESCRIT"]),
            date_prescription__gte=now - timedelta(hours=24),
        )
        .select_related("patient", "type_examen")
        .prefetch_related("resultat")
        .order_by("date_prescription")[:10]
    )

    validations = []
    for exam in urgent_exams:
        elapsed = (now - exam.date_prescription).total_seconds() / 60
        validations.append(
            {
                "patient_id": exam.patient.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "priority": "URGENT" if elapsed > 120 or exam.urgent_priority > 0 else "ROUTINE",
                "elapsed_time_minutes": int(elapsed),
                "test_value": _resultat_text(exam),
                "test_name": _exam_type_name(exam),
            }
        )

    return validations


@router.get("/dashboard/recent-orders", response=List[LaboratoryOrderOut])
def get_recent_orders(request, limit: int = 20):
    """Récupérer les ordres de laboratoire récents"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    now = timezone.now()
    exams = Examen.objects.select_related("patient", "type_examen", "medecin__user").order_by("-date_prescription")[:limit]

    orders = []
    for exam in exams:
        if exam.date_resultat:
            tat = (exam.date_resultat - exam.date_prescription).total_seconds() / 60
        else:
            tat = (now - exam.date_prescription).total_seconds() / 60

        medecin_nom = ''
        if exam.medecin_id and exam.medecin.user_id:
            medecin_nom = f"Dr {exam.medecin.user.last_name}"

        orders.append(
            {
                "order_id": exam.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "department": "Laboratoire",
                "assay": _exam_type_name(exam),
                "status": _sample_status_ui(exam.statut),
                "requested_by": medecin_nom or "Médecin",
                "tat_minutes": int(tat),
            }
        )

    return orders


@router.get("/samples", response=List[SampleOut])
def get_samples(request, status: Optional[str] = None, priority: Optional[str] = None):
    """Récupérer la liste des échantillons"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    exams = Examen.objects.select_related("patient", "type_examen").order_by("-date_prescription")

    if status:
        codes = STATUS_QUERY_MAP.get(status, [status])
        exams = exams.filter(statut__in=codes)
    if priority == 'URGENT':
        exams = exams.filter(urgent_priority__gt=0)

    samples = []
    for exam in exams[:50]:
        samples.append(
            {
                "sample_id": exam.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "test_type": _exam_type_name(exam),
                "priority": "URGENT" if exam.urgent_priority > 0 or exam.statut in ["URGENT", "STAT"] else "ROUTINE",
                "status": _sample_status_ui(exam.statut),
                "collection_date": exam.date_prescription.isoformat(),
                "accession_number": f"ACC{exam.id:06d}",
            }
        )

    return samples


@router.get("/technician-workload", response=List[TechnicianWorkloadOut])
def get_technician_workload(request):
    """Récupérer la charge de travail des techniciens"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    workload = [
        {"technician_id": 1, "technician_name": "Dr. Martin", "assigned_samples": 15, "completed_samples": 12, "workload_percentage": 80.0},
        {"technician_id": 2, "technician_name": "Dr. Dupont", "assigned_samples": 20, "completed_samples": 15, "workload_percentage": 75.0},
        {"technician_id": 3, "technician_name": "Dr. Koffi", "assigned_samples": 10, "completed_samples": 8, "workload_percentage": 80.0},
    ]

    return workload


@router.post("/samples/{sample_id}/assign")
@transaction.atomic
def assign_sample(request, sample_id: int, payload: AssignSampleIn):
    """Assigner un échantillon à un technicien"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    exam = get_object_or_404(Examen, id=sample_id)
    exam.statut = "AFFECTE"
    exam.date_affectation = timezone.now()
    exam.laborantin_affecte_id = payload.technician_id
    exam.save(update_fields=["statut", "date_affectation", "laborantin_affecte_id"])

    return {"success": True, "message": "Échantillon assigné avec succès", "sample_id": sample_id}


@router.post("/samples/{sample_id}/validate")
@transaction.atomic
def validate_sample_result(request, sample_id: int, payload: ValidateSampleIn):
    """Valider le résultat d'un échantillon"""
    _, st, body = require_roles(request, "BIOLOGISTE", "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    exam = get_object_or_404(Examen, id=sample_id)
    ResultatExamen.objects.update_or_create(
        examen=exam,
        defaults={
            "resultat": payload.resultat,
            "valeurs": payload.valeurs or {},
        },
    )
    exam.statut = "VALIDE"
    exam.date_resultat = timezone.now()
    exam.save(update_fields=["statut", "date_resultat"])

    return {"success": True, "message": "Résultat validé avec succès", "sample_id": sample_id}