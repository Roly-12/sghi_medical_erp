from django.shortcuts import render
from django.http import FileResponse
from django.utils import timezone
from ninja import Router, Schema
from ninja.errors import HttpError
from decimal import Decimal
from datetime import datetime
import qrcode
from io import BytesIO
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle
from reportlab.lib import colors
import json

from .models import Examen, TypeExamen, ResultatExamen
from clinical.models import Patient
from clinical.utils.email import envoyer_notification_patient
#from sghi.security import envoyer_notification_patient

router = Router()

# ============== SCHEMAS PYDANTIC ==============

class TypeExamenSchema(Schema):
    nom: str
    code: str
    prix: Decimal
    delai_resultat_heures: int


class CreateExamenSchema(Schema):
    patient_id: int
    type_examen_id: int
    medecin_id: int
    hospitalisation_id: int = None
    notes: str = ""


class UpdateExamenStatusSchema(Schema):
    statut: str  # 'COMMANDÉ', 'PRÉLEVÉ', 'EN_COURS', 'PRÊT', 'VALIDÉ'


class ResultatExamenSchema(Schema):
    resultat: str
    valeurs: dict = {}
    commentaire: str = ""


class ValidateResultatSchema(Schema):
    validated: bool = True
    commentaire: str = ""


# ============== API ENDPOINTS ==============

@router.get("/examens/", tags=["Laboratoire"])
def list_examens(request,
                patient_id: int = None,
                statut: str = None,
                skip: int = 0,
                limit: int = 100):
    """Lister tous les examens avec filtres"""
    examens = Examen.objects.select_related('patient', 'type_examen', 'medecin').all()
    
    if patient_id:
        examens = examens.filter(patient_id=patient_id)
    
    if statut:
        examens = examens.filter(statut=statut)
    
    total = examens.count()
    examens = examens[skip:skip + limit]
    
    return {
        "total": total,
        "examens": [
            {
                "id": ex.id,
                "patient": f"{ex.patient.prenom} {ex.patient.nom}",
                "type_examen": ex.type_examen.nom,
                "statut": ex.statut,
                "date_commande": ex.date_commande.isoformat(),
                "qr_code": ex.qr_code if ex.qr_code else None,
            }
            for ex in examens
        ]
    }


@router.post("/examens/", tags=["Laboratoire"])
def create_examen(request, payload: CreateExamenSchema):
    """Créer un nouvel examen"""
    try:
        patient = Patient.objects.get(pk=payload.patient_id)
        type_examen = TypeExamen.objects.get(pk=payload.type_examen_id)
    except (Patient.DoesNotExist, TypeExamen.DoesNotExist):
        raise HttpError(404, "Patient ou type d'examen non trouvé")
    
    examen = Examen.objects.create(
        patient=patient,
        type_examen=type_examen,
        medecin_id=payload.medecin_id,
        hospitalisation_id=payload.hospitalisation_id,
        notes=payload.notes,
        statut='PRESCRIT'
    )
    
    # Générer QR code
    qr_code = generer_qr_code(examen.id, patient.uuid)
    examen.qr_code = qr_code
    examen.save()
    
    return {
        "id": examen.id,
        "patient": f"{patient.prenom} {patient.nom}",
        "type_examen": type_examen.nom,
        "qr_code": qr_code,
        "statut": "created"
    }


@router.get("/examens/{examen_id}", tags=["Laboratoire"])
def get_examen(request, examen_id: int):
    """Obtenir les détails d'un examen"""
    try:
        examen = Examen.objects.select_related(
            'patient', 'type_examen', 'medecin', 'resultat'
        ).get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")
    
    resultat_data = None
    if hasattr(examen, 'resultat') and examen.resultat:
        resultat_data = {
            "resultat": examen.resultat.resultat,
            "valeurs": examen.resultat.valeurs,
            "commentaire": examen.resultat.commentaire,
            "valide_par": examen.resultat.valide_par.user.username if examen.resultat.valide_par else None,
            "date_validation": examen.resultat.date_validation.isoformat() if examen.resultat.date_validation else None,
        }
    
    return {
        "id": examen.id,
        "patient": f"{examen.patient.prenom} {examen.patient.nom}",
        "type_examen": examen.type_examen.nom,
        "medecin": f"{examen.medecin.user.first_name} {examen.medecin.user.last_name}",
        "statut": examen.statut,
        "qr_code": examen.qr_code,
        "date_commande": examen.date_commande.isoformat(),
        "date_prevue": examen.date_prevue.isoformat() if examen.date_prevue else None,
        "notes": examen.notes,
        "resultat": resultat_data
    }


@router.put("/examens/{examen_id}/status", tags=["Laboratoire"])
def update_examen_status(request, examen_id: int, payload: UpdateExamenStatusSchema):
    """Mettre à jour le statut d'un examen"""
    try:
        examen = Examen.objects.get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")
    
    statuts_valides = ['COMMANDÉ', 'PRÉLEVÉ', 'EN_COURS', 'PRÊT', 'VALIDÉ']
    if payload.statut not in statuts_valides:
        raise HttpError(400, f"Statut invalide. Valides: {', '.join(statuts_valides)}")
    
    examen.statut = payload.statut
    examen.save()
    
    return {
        "id": examen.id,
        "statut": examen.statut,
        "updated_at": timezone.now().isoformat()
    }


@router.post("/examens/{examen_id}/resultats", tags=["Laboratoire"])
def create_resultat(request, examen_id: int, payload: ResultatExamenSchema):
    """Ajouter un résultat pour un examen"""
    try:
        examen = Examen.objects.get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")
    
    if examen.statut == 'VALIDÉ':
        raise HttpError(400, "Impossible de modifier un résultat validé")
    
    # Créer ou mettre à jour le résultat
    resultat, created = ResultatExamen.objects.update_or_create(
        examen=examen,
        defaults={
            'resultat': payload.resultat,
            'valeurs': payload.valeurs,
            'commentaire': payload.commentaire,
        }
    )
    
    examen.statut = 'PRÊT'
    examen.save()
    
    return {
        "id": resultat.id,
        "examen_id": examen_id,
        "resultat": resultat.resultat,
        "statut": "created" if created else "updated"
    }


@router.post("/examens/{examen_id}/resultats/valider", tags=["Laboratoire"])
def validate_resultat(request, examen_id: int, payload: ValidateResultatSchema):
    """Valider un résultat d'examen (biologiste seulement)"""
    try:
        examen = Examen.objects.get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")
    
    if not hasattr(examen, 'resultat') or not examen.resultat:
        raise HttpError(400, "Aucun résultat trouvé pour cet examen")
    
    if examen.resultat.date_validation:
        raise HttpError(400, "Ce résultat a déjà été validé")
    
    # Vérifier que l'utilisateur est biologiste
    # TODO: Ajouter vérification de rôle
    
    resultat = examen.resultat
    resultat.valide_par = request.user.username if request.user else "system"
    resultat.date_validation = timezone.now()
    resultat.save()
    
    examen.statut = 'VALIDÉ'
    examen.save()
    
    # Envoyer notification email au patient si l'adresse existe
    if examen.patient.email:
        envoyer_notification_patient(
            examen.patient.email,
            sujet='Résultat d\'examen disponible',
            message=(
                f"Bonjour {examen.patient.prenom}, votre résultat pour l\'examen "
                f"'{examen.type_examen.nom}' est désormais disponible. "
                "Vous pouvez le consulter depuis votre espace patient."
            ),
            lien=None
        )
    
    return {
        "id": resultat.id,
        "examen_id": examen_id,
        "valide_par": resultat.valide_par,
        "date_validation": resultat.date_validation.isoformat(),
        "statut": "validated"
    }


@router.get("/examens/{examen_id}/pdf", tags=["Laboratoire"])
def get_resultat_pdf(request, examen_id: int):
    """Télécharger le résultat d'examen en PDF avec branding site + QR."""
    from reportlab.lib.pagesizes import A4
    from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle
    from reportlab.lib.styles import getSampleStyleSheet
    from sghi.document_branding import get_site_branding, pdf_header_block, pdf_footer_block, qr_flowable

    try:
        examen = Examen.objects.select_related('patient', 'type_examen', 'medecin').get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")

    if not hasattr(examen, 'resultat') or not examen.resultat:
        raise HttpError(400, "Pas de résultat disponible")

    resultat = examen.resultat
    branding = get_site_branding()
    styles = getSampleStyleSheet()
    pdf_buffer = BytesIO()
    doc = SimpleDocTemplate(pdf_buffer, pagesize=A4, topMargin=18, bottomMargin=18)
    story = pdf_header_block(
        "COMPTE-RENDU DE LABORATOIRE",
        f"Examen n° {examen_id} — {examen.type_examen.nom}",
        branding,
    )

    story.append(Paragraph(f"<b>Patient :</b> {examen.patient.prenom} {examen.patient.nom}", styles['Normal']))
    story.append(Paragraph(f"<b>Code examen :</b> {examen.type_examen.code}", styles['Normal']))
    story.append(Paragraph(f"<b>Prescrit le :</b> {examen.date_commande.strftime('%d/%m/%Y %H:%M')}", styles['Normal']))
    if resultat.date_validation:
        story.append(Paragraph(f"<b>Validé le :</b> {resultat.date_validation.strftime('%d/%m/%Y %H:%M')} par {resultat.valide_par}", styles['Normal']))
    story.append(Spacer(1, 16))
    story.append(Paragraph("<b>RÉSULTAT</b>", styles['Heading2']))
    story.append(Paragraph(resultat.resultat, styles['Normal']))

    if resultat.valeurs:
        story.append(Spacer(1, 12))
        data = [['Paramètre', 'Valeur']]
        for key, value in resultat.valeurs.items():
            data.append([str(key), str(value)])
        table = Table(data, colWidths=[180, 180])
        table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), branding['primary_rl']),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.white),
            ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
        ]))
        story.append(table)

    if resultat.commentaire:
        story.append(Spacer(1, 12))
        story.append(Paragraph("<b>Commentaires</b>", styles['Heading3']))
        story.append(Paragraph(resultat.commentaire, styles['Normal']))

    verify_url = f"{getattr(__import__('django.conf', fromlist=['settings']).settings, 'PUBLIC_BASE_URL', '').rstrip('/')}/api/v1/laboratory/examens/{examen_id}/pdf"
    story.append(Spacer(1, 20))
    story.extend(qr_flowable(verify_url))
    story.extend(pdf_footer_block(branding))

    doc.build(story)
    pdf_buffer.seek(0)
    return FileResponse(pdf_buffer, as_attachment=True, filename=f"resultat_{examen_id}.pdf")


@router.get("/examens/{examen_id}/qrcode", tags=["Laboratoire"])
def get_qrcode(request, examen_id: int):
    """Télécharger le QR code d'un examen"""
    try:
        examen = Examen.objects.get(pk=examen_id)
    except Examen.DoesNotExist:
        raise HttpError(404, "Examen non trouvé")
    
    if not examen.qr_code:
        raise HttpError(400, "QR code non disponible")
    
    # Décoder le QR code base64 et le servir
    import base64
    qr_image = base64.b64decode(examen.qr_code.split(',')[1])
    
    return FileResponse(BytesIO(qr_image), as_attachment=True, filename=f"qrcode_{examen_id}.png")


@router.get("/types-examens/", tags=["Laboratoire"])
def list_type_examens(request):
    """Lister tous les types d'examens"""
    types = TypeExamen.objects.all()
    return [{
        "id": t.id,
        "nom": t.nom,
        "code": t.code,
        "prix": str(t.prix),
        "delai_resultat_heures": t.delai_resultat_heures
    } for t in types]


@router.post("/types-examens/", tags=["Laboratoire"])
def create_type_examen(request, payload: TypeExamenSchema):
    """Créer un nouveau type d'examen"""
    type_examen, created = TypeExamen.objects.get_or_create(
        code=payload.code,
        defaults={
            'nom': payload.nom,
            'prix': payload.prix,
            'delai_resultat_heures': payload.delai_resultat_heures
        }
    )
    
    return {
        "id": type_examen.id,
        "nom": type_examen.nom,
        "code": type_examen.code,
        "statut": "created" if created else "existing"
    }


# ============== HELPER FUNCTIONS ==============

def generer_qr_code(examen_id: int, patient_uuid: str) -> str:
    """Générer un QR code pour un examen"""
    # Créer le contenu du QR code
    qr_content = f"EXAMEN:{examen_id}|PATIENT:{patient_uuid}"
    
    # Générer l'image QR
    qr = qrcode.QRCode(version=1, box_size=10, border=2)
    qr.add_data(qr_content)
    qr.make(fit=True)
    
    qr_image = qr.make_image(fill_color="black", back_color="white")
    
    # Convertir en base64
    import base64
    buffer = BytesIO()
    qr_image.save(buffer, format='PNG')
    buffer.seek(0)
    
    qr_base64 = "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode()
    
    return qr_base64
