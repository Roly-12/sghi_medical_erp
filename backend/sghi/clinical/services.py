"""Services métier SGHL."""
import hashlib
import uuid
from datetime import timedelta
from decimal import Decimal

from django.db import transaction
from django.utils import timezone

from clinical.models import (
    Hospitalisation, Prescription, AuditLog, Patient,
)
from billing.models import Facture, LigneFacture, JournalComptable, Paiement


def audit_metier(user, action, object_type, object_id, old_value=None, new_value=None, ip=''):
    """Audit trail métier avec old/new values (CdC §5)."""
    AuditLog.objects.create(
        user=user,
        role=getattr(getattr(user, 'role', None), 'role', '') if user else '',
        action=action,
        path=f'/metier/{object_type}/{object_id}',
        method='SERVICE',
        object_type=object_type,
        object_id=str(object_id),
        message=action,
        data={'old': old_value, 'new': new_value},
        ip_address=ip,
    )


def signature_ordonnance(prescription_id: int, medecin_id: int, payload: str) -> str:
    raw = f"{prescription_id}:{medecin_id}:{payload}:{timezone.now().isoformat()}"
    return hashlib.sha256(raw.encode()).hexdigest()


@transaction.atomic
def facturer_hospitalisation(hospitalisation_id: int, user=None):
    """Moteur facturation auto : nuitées + actes liés."""
    hosp = Hospitalisation.objects.select_related('patient', 'lit__chambre__service').get(id=hospitalisation_id)
    if Facture.objects.filter(hospitalisation=hosp, statut__in=['EN_ATTENTE', 'PARTIELLEMENT_PAYEE', 'BROUILLON']).exists():
        return {'success': False, 'error': 'Facture déjà ouverte pour cette hospitalisation'}

    facture = Facture.objects.create(
        patient=hosp.patient,
        hospitalisation=hosp,
        date_echeance=(timezone.now().date() + timedelta(days=30)),
        statut='EN_ATTENTE',
    )
    jours = max(1, (timezone.now().date() - hosp.date_entree.date()).days + 1)
    LigneFacture.objects.create(
        facture=facture,
        type_ligne='HOSPITALISATION',
        description=f"Séjour {hosp.lit.chambre.service.nom} — Lit {hosp.lit.numero}",
        quantite=jours,
        prix_unitaire=Decimal('50000'),
    )
    try:
        from laboratory.models import Examen
        for ex in Examen.objects.filter(hospitalisation=hosp, statut__in=['VALIDE', 'PUBLIE']):
            LigneFacture.objects.create(
                facture=facture,
                type_ligne='EXAMEN_LABO',
                description=f"Examen : {ex.type_examen.nom}",
                reference_id=ex.id,
                quantite=1,
                prix_unitaire=ex.type_examen.prix,
            )
    except Exception:
        import logging
        logging.getLogger(__name__).exception(
            'facturer_hospitalisation: échec ajout des lignes EXAMEN_LABO pour '
            'hospitalisation %s — facture %s potentiellement incomplète (examens non facturés).',
            hospitalisation_id, facture.numero_facture,
        )

    for presc in Prescription.objects.filter(hospitalisation=hosp, statut='VALIDEE').prefetch_related('lignes__produit'):
        for lg in presc.lignes.all():
            LigneFacture.objects.create(
                facture=facture,
                type_ligne='MEDICAMENT',
                description=lg.produit.nom,
                reference_id=lg.produit_id,
                quantite=lg.quantite,
                prix_unitaire=lg.produit.prix_vente,
            )

    facture.refresh_from_db()
    _journaliser_ecriture(
        'CREDIT', facture.montant_apres_reduction,
        f"Facture auto {facture.numero_facture}", facture, user,
    )
    return {'success': True, 'facture_id': facture.id, 'numero': facture.numero_facture}


def _journaliser_ecriture(type_ecriture, montant, libelle, facture=None, user=None):
    ref = f"JNL-{uuid.uuid4().hex[:10].upper()}"
    JournalComptable.objects.create(
        reference=ref,
        type_ecriture=type_ecriture,
        libelle=libelle,
        montant=Decimal(str(montant)),
        facture=facture,
        utilisateur=user,
    )


@transaction.atomic
def enregistrer_paiement_avec_journal(facture_id, montant, mode, reference='', user=None):
    facture = Facture.objects.get(id=facture_id)
    paiement = Paiement.objects.create(
        facture=facture, montant=montant, mode_paiement=mode, reference=reference,
    )
    _journaliser_ecriture('DEBIT', montant, f"Paiement {mode} — {facture.numero_facture}", facture, user)
    return paiement


def detecter_doses_omises():
    from clinical.models import AdministrationSoin
    limite = timezone.now()
    return AdministrationSoin.objects.filter(
        statut='PREVU', date_prevue__lt=limite,
    ).update(statut='OMIS')
