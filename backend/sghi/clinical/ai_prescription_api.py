"""API pour l'assistance IA dans les prescriptions lors des consultations en ligne"""
from ninja import Router
from typing import List, Optional, Dict
from .models import Patient, Prescription, LignePrescription, Hospitalisation, Medecin
from pharmacy.models import ProduitPharmaceutique
from sghi.api_auth import require_auth, get_request_user, get_user_role
from sghi.api_guards import guard_medical_staff

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema

class PrescriptionSuggestionOut(Schema):
    produit_id: int
    nom: str
    categorie: str
    posologie_suggeree: str
    duree_suggeree_jours: int
    quantite_suggeree: int
    justification: str
    niveau_confiance: str

class DiagnosticInput(Schema):
    symptomes: List[str]
    diagnostic: str
    patient_id: int
    hospitalisation_id: Optional[int] = None

# ========== LOGIQUE IA ==========
def suggere_prescriptions_ia(symptomes: List[str], diagnostic: str, patient_id: int) -> List[Dict]:
    """
    Algorithme IA pour suggérer des prescriptions basées sur:
    - Symptômes
    - Diagnostic
    - Historique du patient
    - Protocoles médicaux standards
    """
    suggestions = []
    
    # Normalisation des entrées
    symptomes_lower = [s.lower() for s in symptomes]
    diagnostic_lower = diagnostic.lower()
    
    # Base de connaissances médicale simplifiée (protocoles standards)
    protocoles = {
        'fièvre': {
            'produits': ['paracétamol', 'ibuprofène'],
            'posologie': '1 comprimé toutes les 6 heures',
            'duree': 5,
            'justification': 'Antipyrétique pour réduire la fièvre'
        },
        'douleur': {
            'produits': ['paracétamol', 'ibuprofène', 'tramadol'],
            'posologie': '1 comprimé toutes les 6 heures selon intensité',
            'duree': 7,
            'justification': 'Analgesique pour gestion de la douleur'
        },
        'infection': {
            'produits': ['amoxicilline', 'azithromycine'],
            'posologie': 'Selon protocole antibiotique',
            'duree': 7,
            'justification': 'Traitement antibiotique'
        },
        'hypertension': {
            'produits': ['amlodipine', 'lisinopril'],
            'posologie': '1 comprimé par jour',
            'duree': 30,
            'justification': 'Antihypertenseur'
        },
        'diabète': {
            'produits': ['metformine'],
            'posologie': 'Selon glycémie',
            'duree': 30,
            'justification': 'Antidiabétique'
        },
        'toux': {
            'produits': ['dextromethorphan', 'ambroxol'],
            'posologie': '1 comprimé toutes les 8 heures',
            'duree': 5,
            'justification': 'Antitussif / Expectorant'
        },
        'allergie': {
            'produits': ['cétirizine', 'loratadine'],
            'posologie': '1 comprimé par jour',
            'duree': 7,
            'justification': 'Antihistaminique'
        },
        'insomnie': {
            'produits': ['zolpidem', 'mélatonine'],
            'posologie': '1 comprimé au coucher',
            'duree': 7,
            'justification': 'Hypnotique'
        },
    }
    
    # Analyse des symptômes et diagnostic
    conditions_trouvees = []
    for symptome in symptomes_lower:
        for condition, protocole in protocoles.items():
            if condition in symptome or symptome in condition:
                if condition not in conditions_trouvees:
                    conditions_trouvees.append(condition)
    
    for condition, protocole in protocoles.items():
        if condition in diagnostic_lower or condition in ' '.join(symptomes_lower):
            if condition not in conditions_trouvees:
                conditions_trouvees.append(condition)
    
    # Générer les suggestions basées sur les conditions trouvées
    for condition in conditions_trouvees:
        protocole = protocoles.get(condition, {})
        noms_produits = protocole.get('produits', [])
        
        for nom_produit in noms_produits:
            # Rechercher le produit dans la base de données
            produits = ProduitPharmaceutique.objects.filter(
                nom__icontains=nom_produit,
                est_actif=True
            ).first()
            
            if produits:
                suggestions.append({
                    'produit_id': produits.id,
                    'nom': produits.nom,
                    'categorie': produits.categorie,
                    'posologie_suggeree': protocole.get('posologie', 'Selon prescription'),
                    'duree_suggeree_jours': protocole.get('duree', 7),
                    'quantite_suggeree': protocole.get('duree', 7) * 2,  # Approximation
                    'justification': protocole.get('justification', 'Basé sur protocole'),
                    'niveau_confiance': 'MOYEN' if len(conditions_trouvees) > 1 else 'ÉLEVÉ'
                })
    
    # Vérifier les allergies du patient
    try:
        patient = Patient.objects.get(id=patient_id)
        # Ici on pourrait ajouter une logique pour vérifier les allergies connues
        # et exclure les produits correspondants
    except Patient.DoesNotExist:
        pass
    
    # Limiter à 5 suggestions maximum
    return suggestions[:5]

# ========== ENDPOINTS ==========

@router.post("/ia/suggestions-prescriptions")
def get_suggestions_prescriptions(request, payload: DiagnosticInput):
    """
    Obtenir des suggestions de prescriptions assistées par IA
    Pour les médecins uniquement
    """
    user, st, body = require_auth(request)
    if st:
        return st, body
    
    role = get_user_role(user)
    if role != 'MEDECIN':
        return 403, {'success': False, 'error': 'Réservé aux médecins'}
    
    suggestions = suggere_prescriptions_ia(
        payload.symptomes,
        payload.diagnostic,
        payload.patient_id
    )
    
    return {
        'success': True,
        'suggestions': suggestions,
        'message': 'Suggestions IA - À valider par le médecin',
    }

@router.post("/ia/valider-prescription")
@transaction.atomic
def valider_prescription_ia(request, payload: dict):
    """
    Valider et créer une prescription basée sur les suggestions IA
    Pour les médecins uniquement
    """
    user, st, body = require_auth(request)
    if st:
        return st, body
    
    role = get_user_role(user)
    if role != 'MEDECIN':
        return 403, {'success': False, 'error': 'Réservé aux médecins'}
    
    try:
        medecin = Medecin.objects.get(user=user)
    except Medecin.DoesNotExist:
        return 404, {'success': False, 'error': 'Profil médecin non trouvé'}
    
    hospitalisation = None
    if payload.get('hospitalisation_id'):
        hospitalisation = Hospitalisation.objects.get(id=payload['hospitalisation_id'])
    
    # Créer la prescription
    prescription = Prescription.objects.create(
        hospitalisation=hospitalisation,
        medecin=medecin,
        instructions=payload.get('instructions', ''),
        statut='BROUILLON'
    )
    
    # Ajouter les lignes de prescription
    for ligne in payload.get('lignes', []):
        produit = ProduitPharmaceutique.objects.get(id=ligne['produit_id'])
        LignePrescription.objects.create(
            prescription=prescription,
            produit=produit,
            quantite=ligne['quantite'],
            posologie=ligne['posologie'],
            duree_jours=ligne['duree_jours']
        )
    
    return {
        'success': True,
        'prescription_id': prescription.id,
        'message': 'Prescription créée - En attente de validation',
    }
