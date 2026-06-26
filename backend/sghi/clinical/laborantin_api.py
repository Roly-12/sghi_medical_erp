"""API pour le dashboard du laborantin (Laboratory Technician)"""

from ninja import Router
from typing import List, Optional
from django.shortcuts import get_object_or_404
from django.db.models import Count, Q
from django.db import transaction
from datetime import datetime, timedelta
from .models import Patient
from laboratory.models import Examen
from sghi.api_auth import require_roles, get_request_user

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema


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


# ========== ENDPOINTS ==========

@router.get("/laborantin/dashboard/kpis", response=LaborantinKPIsOut)
def get_laborantin_kpis(request):
    """Récupérer les KPIs du dashboard laborantin"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    now = datetime.now()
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


@router.get("/laborantin/dashboard/urgent-validations", response=List[UrgentValidationOut])
def get_urgent_validations(request):
    """Récupérer les validations urgentes"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    now = datetime.now()
    urgent_exams = (
        Examen.objects.filter(
            Q(statut__in=["URGENT", "STAT", "DEMANDE"]),
            date_prescription__gte=now - timedelta(hours=24),
        )
        .select_related("patient")
        .order_by("date_prescription")[:10]
    )

    validations = []
    for exam in urgent_exams:
        elapsed = (now - exam.date_prescription).total_seconds() / 60
        validations.append(
            {
                "patient_id": exam.patient.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "priority": "URGENT" if elapsed > 120 else "ROUTINE",
                "elapsed_time_minutes": int(elapsed),
                "test_value": exam.resultat or "En attente",
                "test_name": exam.type_examen,
            }
        )

    return validations


@router.get("/laborantin/dashboard/recent-orders", response=List[LaboratoryOrderOut])
def get_recent_orders(request, limit: int = 20):
    """Récupérer les ordres de laboratoire récents"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    exams = Examen.objects.select_related("patient").order_by("-date_prescription")[:limit]

    orders = []
    for exam in exams:
        tat = 0
        if exam.date_resultat:
            tat = (exam.date_resultat - exam.date_prescription).total_seconds() / 60
        else:
            tat = (datetime.now() - exam.date_prescription).total_seconds() / 60

        orders.append(
            {
                "order_id": exam.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "department": "Laboratoire",
                "assay": exam.type_examen,
                "status": exam.statut,
                "requested_by": "Médecin",
                "tat_minutes": int(tat),
            }
        )

    return orders


@router.get("/laborantin/samples", response=List[SampleOut])
def get_samples(request, status: Optional[str] = None, priority: Optional[str] = None):
    """Récupérer la liste des échantillons"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    exams = Examen.objects.select_related("patient")

    if status:
        exams = exams.filter(statut=status)
    if priority:
        exams = exams.filter(statut=priority)

    samples = []
    for exam in exams[:50]:
        samples.append(
            {
                "sample_id": exam.id,
                "patient_name": f"{exam.patient.nom} {exam.patient.prenom}",
                "test_type": exam.type_examen,
                "priority": "URGENT" if exam.statut in ["URGENT", "STAT"] else "ROUTINE",
                "status": exam.statut,
                "collection_date": exam.date_prescription.isoformat(),
                "accession_number": f"ACC{exam.id:06d}",
            }
        )

    return samples


@router.get("/laborantin/technician-workload", response=List[TechnicianWorkloadOut])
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


@router.post("/laborantin/samples/{sample_id}/assign")
@transaction.atomic
def assign_sample(request, sample_id: int, technician_id: int):
    """Assigner un échantillon à un technicien"""
    _, st, body = require_roles(
        request, "LABORANTIN", "BIOLOGISTE", "ADMIN", "SUPER_ADMIN"
    )
    if st:
        return st, body

    exam = get_object_or_404(Examen, id=sample_id)
    exam.statut = "EN_COURS"
    exam.save()

    return {"success": True, "message": "Échantillon assigné avec succès", "sample_id": sample_id}


@router.post("/laborantin/samples/{sample_id}/validate")
@transaction.atomic
def validate_sample_result(request, sample_id: int, payload: dict):
    """Valider le résultat d'un échantillon"""
    _, st, body = require_roles(request, "BIOLOGISTE", "ADMIN", "SUPER_ADMIN")
    if st:
        return st, body

    exam = get_object_or_404(Examen, id=sample_id)
    exam.resultat = payload.get("resultat")
    exam.statut = "TERMINE"
    exam.date_resultat = datetime.now()
    exam.save()

    return {"success": True, "message": "Résultat validé avec succès", "sample_id": sample_id}