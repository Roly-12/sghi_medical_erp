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


def verifier_eligibilite_paiement(patient_id: int, mode_paiement: str) -> tuple[bool, str | None]:
    """Vérifie si le patient peut effectuer un paiement."""
    if mode_paiement in ('MTN', 'AIRTEL'):
        if not patient_consultation_est_payee(patient_id):
            return False, 'Reçu de consultation requis pour le paiement mobile.'
        if not patient_consultation_exists(patient_id):
            return False, 'Aucune consultation trouvée pour ce patient.'
    return True, None


def eligibility_payload(patient_id: int) -> dict:
    ok, message = verifier_eligibilite_examen(patient_id)
    return {
        'patient_id': patient_id,
        'consultation_payee': ok,
        'peut_passer_examens': ok,
        'message': message or '',
    }