from celery import shared_task
from django.core.cache import cache
from django.conf import settings as djsettings


def _dashboard_payload():
    from clinical.models import Patient, Lit, Hospitalisation
    from pharmacy.models import ProduitPharmaceutique
    from laboratory.models import Examen
    from billing.models import Facture

    total_lits = Lit.objects.count()
    lits_occupes = Lit.objects.filter(occupe=True).count()
    taux_occupation = int((lits_occupes / total_lits * 100)) if total_lits > 0 else 0
    produits_critiques = len([p for p in ProduitPharmaceutique.objects.filter(est_actif=True) if p.est_critique()])
    return {
        'total_patients': Patient.objects.count(),
        'lits_occupes': lits_occupes,
        'total_lits': total_lits,
        'taux_occupation': taux_occupation,
        'hospitalisations_actives': Hospitalisation.objects.filter(statut='ACTIVE').count(),
        'produits_critiques': produits_critiques,
        'factures_payees': Facture.objects.filter(statut='PAYEE').count(),
        'examens_en_attente': Examen.objects.filter(
            statut__in=['PRESCRIT', 'EN_COURS', 'AFFECTE', 'ANALYSE'],
        ).count(),
        'cached': True,
    }


@shared_task(name='clinical.refresh_dashboard_cache')
def refresh_dashboard_cache():
    """Pré-charge les statistiques tableau de bord (Redis si REDIS_URL)."""
    data = _dashboard_payload()
    ttl = getattr(djsettings, 'DASHBOARD_CACHE_SECONDS', 60)
    cache.set('dashboard_stats', data, ttl)
    return data


@shared_task(name='clinical.send_rdv_notification')
def send_rdv_notification(rdv_id: int, action: str, ancienne_date_iso: str = None):
    from clinical.models import RendezVous
    from clinical.rdv_notifications import notifier_rdv
    from django.utils.dateparse import parse_datetime

    rdv = RendezVous.objects.select_related('patient', 'medecin__user').get(id=rdv_id)
    ancienne = parse_datetime(ancienne_date_iso) if ancienne_date_iso else None
    return notifier_rdv(rdv, action, ancienne_date=ancienne)
