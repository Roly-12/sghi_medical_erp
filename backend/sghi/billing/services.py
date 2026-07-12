"""Règles métier facturation — hiérarchie consultation → examens."""
from billing.models import Facture, LigneFacture


def patient_consultation_est_payee(patient_id: int) -> bool:
    """True si le patient a au moins une facture soldée contenant une ligne CONSULTATION."""
    return LigneFacture.objects.filter(
        facture__patient_id=patient_id,
        type_ligne='CONSULTATION',
        facture__statut='PAYEE',
    ).exists()


def patient_consultation_exists(patient_id: int) -> bool:
    """True si le patient a au moins une consultation enregistrée."""
    return LigneFacture.objects.filter(
        facture__patient_id=patient_id,
        type_ligne='CONSULTATION',
    ).exists()


def verifier_eligibilite_examen(patient_id: int) -> tuple[bool, str | None]:
    if patient_consultation_est_payee(patient_id):
        return True, None
    return (
        False,
        'La consultation doit être réglée avant de prescrire ou facturer des examens de laboratoire.',
    )


def verifier_eligibilite_paiement(
    patient_id: int,
    mode_paiement: str,
    facture_id: int | None = None,
) -> tuple[bool, str | None]:
    """Vérifie si le patient peut effectuer un paiement mobile.

  - Payer une facture de consultation : toujours autorisé (premier paiement mobile).
  - Payer labo / pharmacie / autre : consultation déjà soldée requise.
    """
    if mode_paiement not in ('MTN', 'AIRTEL', 'ORANGE'):
        return True, None

    if not patient_consultation_exists(patient_id):
        # Facture pharmacie seule sans consultation en base : autoriser le paiement de la facture courante
        if facture_id and LigneFacture.objects.filter(facture_id=facture_id).exists():
            return True, None
        return False, 'Aucune consultation trouvée pour ce patient.'

    if facture_id and LigneFacture.objects.filter(
        facture_id=facture_id, type_ligne='CONSULTATION'
    ).exists():
        return True, None

    if not patient_consultation_est_payee(patient_id):
        return False, (
            'La consultation doit être réglée avant un paiement mobile '
            'pour les autres prestations (examens, pharmacie, etc.).'
        )

    return True, None


def eligibility_payload(patient_id: int) -> dict:
    ok, message = verifier_eligibilite_examen(patient_id)
    return {
        'patient_id': patient_id,
        'consultation_payee': ok,
        'peut_passer_examens': ok,
        'message': message or '',
    }