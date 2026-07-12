"""Statistiques calculées en temps réel depuis la base — pas de cache obsolète."""
from datetime import timedelta

from django.contrib.auth.models import User
from django.db.models import Sum
from django.utils import timezone

from sghi.api_auth import get_user_role, get_patient_profile


def _month_start():
    now = timezone.now()
    return now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)


def live_user_stats(user: User) -> dict:
    """Compteurs réels pour l'utilisateur connecté."""
    from clinical.models import Consultation, RendezVous, Prescription, Hospitalisation
    from laboratory.models import Examen
    from billing.models import Facture

    role = get_user_role(user)
    month_start = _month_start()
    stats = {
        'user_id': user.id,
        'username': user.username,
        'nb_consultations': 0,
        'nb_consultations_ce_mois': 0,
        'nb_rdv': 0,
        'nb_rdv_ce_mois': 0,
        'nb_prescriptions': 0,
        'nb_prescriptions_ce_mois': 0,
        'nb_hospitalisations': 0,
        'nb_hospitalisations_actives': 0,
        'nb_examens': 0,
        'nb_examens_ce_mois': 0,
        'total_factures': 0.0,
        'total_factures_ce_mois': 0.0,
        'derniere_activite': timezone.now().isoformat(),
        'metriques_personnalisees': {},
    }

    if role == 'PATIENT':
        patient = get_patient_profile(user)
        if patient:
            cons = Consultation.objects.filter(patient=patient)
            rdvs = RendezVous.objects.filter(patient=patient)
            hosps = Hospitalisation.objects.filter(patient=patient)
            exams = Examen.objects.filter(patient=patient)
            facts = Facture.objects.filter(patient=patient)
            stats['nb_consultations'] = cons.count()
            stats['nb_consultations_ce_mois'] = cons.filter(date_consultation__gte=month_start).count()
            stats['nb_rdv'] = rdvs.count()
            stats['nb_rdv_ce_mois'] = rdvs.filter(date_heure__gte=month_start).count()
            stats['nb_hospitalisations'] = hosps.count()
            stats['nb_hospitalisations_actives'] = hosps.filter(statut='ACTIVE').count()
            stats['nb_examens'] = exams.count()
            stats['nb_examens_ce_mois'] = exams.filter(date_prescription__gte=month_start).count()
            stats['nb_prescriptions'] = Prescription.objects.filter(
                hospitalisation__patient=patient
            ).count()
            total = facts.aggregate(s=Sum('montant_total'))['s'] or 0
            stats['total_factures'] = float(total)
            month_total = facts.filter(date_creation__gte=month_start).aggregate(s=Sum('montant_total'))['s'] or 0
            stats['total_factures_ce_mois'] = float(month_total)

    elif role == 'MEDECIN':
        medecin = getattr(user, 'medecin_profile', None)
        if medecin:
            cons = Consultation.objects.filter(medecin=medecin)
            rdvs = RendezVous.objects.filter(medecin=medecin)
            stats['nb_consultations'] = cons.count()
            stats['nb_consultations_ce_mois'] = cons.filter(date_consultation__gte=month_start).count()
            stats['nb_rdv'] = rdvs.count()
            stats['nb_rdv_ce_mois'] = rdvs.filter(date_heure__gte=month_start).count()
            stats['nb_prescriptions'] = Prescription.objects.filter(medecin=medecin).count()
            stats['nb_prescriptions_ce_mois'] = Prescription.objects.filter(
                medecin=medecin, date_prescription__gte=month_start
            ).count()
            stats['nb_hospitalisations_actives'] = Hospitalisation.objects.filter(
                medecin_referent=medecin, statut='ACTIVE'
            ).count()

    elif role in ('LABORANTIN', 'BIOLOGISTE'):
        exams = Examen.objects.all()
        stats['nb_examens'] = exams.count()
        stats['nb_examens_ce_mois'] = exams.filter(date_prescription__gte=month_start).count()
        stats['metriques_personnalisees'] = {
            'en_attente': exams.filter(statut__in=['DEMANDE', 'PRESCRIT']).count(),
            'en_cours': exams.filter(statut__in=['EN_COURS', 'ANALYSE', 'AFFECTE']).count(),
            'termines': exams.filter(statut__in=['VALIDE', 'PUBLIE', 'TERMINE']).count(),
        }

    elif role in ('COMPTABLE', 'SECRETAIRE', 'ADMIN', 'SUPER_ADMIN'):
        facts = Facture.objects.all()
        stats['total_factures'] = float(facts.aggregate(s=Sum('montant_total'))['s'] or 0)
        stats['total_factures_ce_mois'] = float(
            facts.filter(date_creation__gte=month_start).aggregate(s=Sum('montant_total'))['s'] or 0
        )
        stats['nb_rdv'] = RendezVous.objects.count()

    return stats


def live_role_stats(role_code: str) -> dict:
    """Agrégats réels par rôle — reflète l'état actuel de la base."""
    from clinical.models import Consultation, RendezVous, Prescription, Hospitalisation
    from laboratory.models import Examen
    from billing.models import Facture

    role_code = role_code.upper()
    month_start = _month_start()

    users_with_role = [
        u for u in User.objects.filter(is_active=True)
        if get_user_role(u) == role_code
    ]

    base = {
        'role': role_code,
        'total_utilisateurs': len(users_with_role),
        'nb_consultations_total': 0,
        'nb_consultations_ce_mois': 0,
        'nb_rdv_total': 0,
        'nb_rdv_ce_mois': 0,
        'nb_prescriptions_total': 0,
        'nb_prescriptions_ce_mois': 0,
        'nb_hospitalisations_actives': 0,
        'nb_examens_total': 0,
        'nb_examens_ce_mois': 0,
        'total_factures': 0.0,
        'total_factures_ce_mois': 0.0,
    }

    if role_code in ('MEDECIN', 'ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'):
        base['nb_consultations_total'] = Consultation.objects.count()
        base['nb_consultations_ce_mois'] = Consultation.objects.filter(
            date_consultation__gte=month_start
        ).count()
        base['nb_rdv_total'] = RendezVous.objects.count()
        base['nb_rdv_ce_mois'] = RendezVous.objects.filter(date_heure__gte=month_start).count()
        base['nb_prescriptions_total'] = Prescription.objects.count()
        base['nb_prescriptions_ce_mois'] = Prescription.objects.filter(
            date_prescription__gte=month_start
        ).count()
        base['nb_hospitalisations_actives'] = Hospitalisation.objects.filter(statut='ACTIVE').count()

    if role_code in ('LABORANTIN', 'BIOLOGISTE', 'MEDECIN', 'ADMIN', 'SUPER_ADMIN'):
        base['nb_examens_total'] = Examen.objects.count()
        base['nb_examens_ce_mois'] = Examen.objects.filter(date_prescription__gte=month_start).count()

    if role_code in ('COMPTABLE', 'SECRETAIRE', 'ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'):
        facts = Facture.objects.all()
        base['total_factures'] = float(facts.aggregate(s=Sum('montant_total'))['s'] or 0)
        base['total_factures_ce_mois'] = float(
            facts.filter(date_creation__gte=month_start).aggregate(s=Sum('montant_total'))['s'] or 0
        )

    if role_code == 'PATIENT':
        from clinical.models import Patient
        base['nb_rdv_total'] = RendezVous.objects.count()
        base['nb_consultations_total'] = Consultation.objects.count()
        base['total_utilisateurs'] = Patient.objects.count()

    return base
