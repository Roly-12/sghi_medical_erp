"""API pour les médecins avec regroupement IA des rendez-vous par priorité et cas"""
from ninja import Router
from datetime import datetime, timedelta
from typing import List, Optional
from .models import RendezVous, Patient, Medecin, Hospitalisation
from sghi.api_auth import require_auth, get_request_user, get_user_role
from sghi.api_guards import guard_medical_staff

router = Router()

# ========== SCHEMAS ==========
from ninja import Schema

class RendezVousGroupeOut(Schema):
    priorite: str
    categorie: str
    description: str
    rendez_vous: List[dict]

class RendezVousOut(Schema):
    id: int
    patient: str
    patient_id: int
    date_heure: str
    motif: str
    statut: str
    priorite_ia: str
    categorie_ia: str
    urgence: bool

# ========== ENDPOINTS ==========

def analyser_priorite_ia(rdv):
    """
    Analyse intelligente du rendez-vous pour déterminer la priorité et la catégorie
    Basée sur: date, motif, statut, historique patient
    """
    now = datetime.now()
    priorite = "NORMALE"
    categorie = "CONSULTATION_ROUTINE"
    urgence = False
    
    # Analyse de l'urgence basée sur la date
    if rdv.date_heure <= now + timedelta(hours=2):
        priorite = "CRITIQUE"
        urgence = True
    elif rdv.date_heure <= now + timedelta(hours=24):
        priorite = "HAUTE"
    elif rdv.date_heure <= now + timedelta(days=3):
        priorite = "MOYENNE"
    
    # Analyse basée sur le motif
    motif_lower = rdv.motif.lower() if rdv.motif else ""
    if any(motif in motif_lower for motif in ['urgence', 'douleur', 'fièvre', 'accident', 'crise']):
        priorite = "CRITIQUE"
        urgence = True
        categorie = "URGENCE"
    elif any(motif in motif_lower for motif in ['suivi', 'contrôle', 'routine']):
        categorie = "SUIVI"
    elif any(motif in motif_lower for motif in ['première', 'nouveau', 'bilan']):
        categorie = "NOUVEAU_PATIENT"
    
    # Analyse basée sur le statut
    if rdv.statut == 'DEMANDE':
        if priorite == "NORMALE":
            priorite = "MOYENNE"
    elif rdv.statut == 'CONFIRME':
        pass  # Garder la priorité calculée
    elif rdv.statut == 'TERMINE':
        priorite = "TERMINE"
    
    # Analyse basée sur l'historique du patient
    try:
        hospitalisations_actives = Hospitalisation.objects.filter(
            patient=rdv.patient, statut='ACTIVE'
        ).count()
        if hospitalisations_actives > 0:
            categorie = "PATIENT_HOSPITALISE"
            if priorite in ["NORMALE", "MOYENNE"]:
                priorite = "HAUTE"
    except:
        pass
    
    return {
        'priorite': priorite,
        'categorie': categorie,
        'urgence': urgence
    }

@router.get("/medecin/rendez-vous-groupes", response=List[RendezVousGroupeOut])
def get_rendez_vous_groupes(request):
    """
    Récupérer les rendez-vous groupés par priorité et catégorie (IA)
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
    
    # Récupérer tous les rendez-vous du médecin
    rdvs = RendezVous.objects.filter(
        medecin=medecin,
        statut__in=['DEMANDE', 'CONFIRME']
    ).select_related('patient').order_by('date_heure')
    
    # Analyser et regrouper par IA
    groupes = {
        'CRITIQUE': [],
        'HAUTE': [],
        'MOYENNE': [],
        'NORMALE': []
    }
    
    categories = {
        'URGENCE': 'Urgences',
        'PATIENT_HOSPITALISE': 'Patients hospitalisés',
        'NOUVEAU_PATIENT': 'Nouveaux patients',
        'SUIVI': 'Suivi',
        'CONSULTATION_ROUTINE': 'Consultations de routine'
    }
    
    for rdv in rdvs:
        analyse = analyser_priorite_ia(rdv)
        rdv_data = {
            'id': rdv.id,
            'patient': str(rdv.patient),
            'patient_id': rdv.patient.id,
            'date_heure': rdv.date_heure.isoformat(),
            'motif': rdv.motif,
            'statut': rdv.statut,
            'priorite_ia': analyse['priorite'],
            'categorie_ia': analyse['categorie'],
            'urgence': analyse['urgence']
        }
        
        if analyse['priorite'] in groupes:
            groupes[analyse['priorite']].append(rdv_data)
    
    # Construire la réponse
    result = []
    for priorite in ['CRITIQUE', 'HAUTE', 'MOYENNE', 'NORMALE']:
        if groupes[priorite]:
            # Regrouper par catégorie dans chaque priorité
            categories_dans_priorite = {}
            for rdv in groupes[priorite]:
                cat = rdv['categorie_ia']
                if cat not in categories_dans_priorite:
                    categories_dans_priorite[cat] = []
                categories_dans_priorite[cat].append(rdv)
            
            for cat, rdv_list in categories_dans_priorite.items():
                result.append({
                    'priorite': priorite,
                    'categorie': categories.get(cat, cat),
                    'description': f"{len(rdv_list)} rendez-vous",
                    'rendez_vous': rdv_list
                })
    
    return result

@router.get("/medecin/rendez-vous", response=List[RendezVousOut])
def get_rendez_vous_medecin(request, statut: Optional[str] = None):
    """
    Liste des rendez-vous du médecin avec analyse IA de priorité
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
    
    rdvs = RendezVous.objects.filter(medecin=medecin).select_related('patient')
    
    if statut:
        rdvs = rdvs.filter(statut=statut)
    
    rdvs = rdvs.order_by('date_heure')
    
    result = []
    for rdv in rdvs:
        analyse = analyser_priorite_ia(rdv)
        result.append({
            'id': rdv.id,
            'patient': str(rdv.patient),
            'patient_id': rdv.patient.id,
            'date_heure': rdv.date_heure.isoformat(),
            'motif': rdv.motif,
            'statut': rdv.statut,
            'priorite_ia': analyse['priorite'],
            'categorie_ia': analyse['categorie'],
            'urgence': analyse['urgence']
        })
    
    return result
