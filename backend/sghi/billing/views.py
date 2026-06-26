from django.shortcuts import render, get_object_or_404
from django.http import FileResponse, HttpResponse
from django.utils import timezone
from django.db.models import Q, Sum
from ninja import Router, Schema
from ninja.errors import HttpError
from decimal import Decimal
from datetime import datetime, timedelta
import json
from io import BytesIO
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_RIGHT
import qrcode
import base64

from .models import Facture, LigneFacture, Paiement, Assurance, PatientAssurance
from clinical.models import Patient, ParametresSite

router = Router()


def _safe_hex_color(value, default='#003b72'):
    """ReportLab exige le préfixe # pour les couleurs hex (ex. #003b72)."""
    raw = (value or default).strip()
    if not raw.startswith('#'):
        raw = f'#{raw}'
    try:
        return colors.HexColor(raw)
    except (ValueError, TypeError):
        return colors.HexColor(default)


def facture_public_url(facture) -> str:
    """URL scannée via QR — affiche la facture complète."""
    from django.conf import settings
    from urllib.parse import quote
    base = getattr(settings, 'PUBLIC_BASE_URL', 'http://127.0.0.1:8000').rstrip('/')
    numero = quote(facture.numero_facture, safe='')
    return f'{base}/api/billing/factures/{facture.id}/public?numero={numero}'

# ============== SCHEMAS PYDANTIC ==============

class LigneFactureSchema(Schema):
    type_ligne: str
    description: str
    quantite: int = 1
    prix_unitaire: Decimal

class CreateFactureSchema(Schema):
    patient_id: int
    hospitalisation_id: int = None
    date_echeance: str
    notes: str = ""
    items: list[LigneFactureSchema]

class UpdateFactureSchema(Schema):
    date_echeance: str = None
    notes: str = None
    statut: str = None

class PaiementSchema(Schema):
    montant: Decimal
    mode_paiement: str
    reference: str = ""
    notes: str = ""

# ============== FONCTIONS UTILITAIRES ==============

def generer_numero_facture():
    """Génère un numéro de facture unique au format INV-2025-0001"""
    annee = timezone.now().year
    mois = timezone.now().month
    dernier = Facture.objects.filter(
        date_creation__year=annee,
        date_creation__month=mois
    ).order_by('-id').first()
    
    if dernier:
        num = int(dernier.numero_facture.split('-')[-1]) + 1
    else:
        num = 1
    
    return f"INV-{annee}{mois:02d}-{num:04d}"

# ============== ENDPOINTS API ==============

@router.get("/factures/", tags=["Facturation"])
def list_factures(request, 
                  patient_id: int = None, 
                  statut: str = None,
                  skip: int = 0,
                  limit: int = 100):
    """Lister toutes les factures avec filtres"""
    factures = Facture.objects.all()
    
    if patient_id:
        factures = factures.filter(patient_id=patient_id)
    
    if statut:
        factures = factures.filter(statut=statut)
    
    total = factures.count()
    factures = factures[skip:skip + limit]
    
    return {
        "total": total,
        "factures": [
            {
                "id": f.id,
                "numero_facture": f.numero_facture,
                "patient": f"{f.patient.prenom} {f.patient.nom}",
                "date_creation": f.date_creation.isoformat(),
                "montant_total": str(f.montant_total),
                "montant_apres_reduction": str(f.montant_apres_reduction),
                "montant_restant": f.montant_restant(),
                "statut": f.statut,
            }
            for f in factures
        ]
    }


@router.get("/factures/stats", tags=["Facturation"])
def get_facture_stats(request):
    """Statistiques de facturation"""
    total_factures = Facture.objects.count()
    total_impaye = Facture.objects.filter(statut='EN_ATTENTE').aggregate(
        total=Sum('montant_apres_reduction')
    )['total'] or 0
    
    total_paye = Facture.objects.filter(statut='PAYEE').aggregate(
        total=Sum('montant_apres_reduction')
    )['total'] or 0
    
    return {
        "total_factures": total_factures,
        "total_impaye": float(total_impaye),
        "total_paye": float(total_paye),
        "taux_recouvrement": float(total_paye / (total_paye + total_impaye) * 100) if (total_paye + total_impaye) > 0 else 0
    }


@router.post("/factures/", tags=["Facturation"])
def create_facture(request, payload: CreateFactureSchema):
    """Créer une nouvelle facture"""
    patient = get_object_or_404(Patient, id=payload.patient_id)
    
    # Générer numéro de facture
    numero_facture = generer_numero_facture()
    
    # Créer la facture
    facture = Facture.objects.create(
        numero_facture=numero_facture,
        patient=patient,
        hospitalisation_id=payload.hospitalisation_id,
        date_echeance=datetime.strptime(payload.date_echeance, "%Y-%m-%d").date(),
        notes=payload.notes,
        statut='EN_ATTENTE'
    )
    
    montant_total = Decimal('0')
    
    # Ajouter les lignes
    for item_data in payload.items:
        ligne = LigneFacture.objects.create(
            facture=facture,
            type_ligne=item_data.type_ligne,
            description=item_data.description,
            quantite=item_data.quantite,
            prix_unitaire=item_data.prix_unitaire
        )
        montant_total += ligne.total
    
    facture.montant_total = montant_total
    facture.montant_apres_reduction = montant_total
    facture.save()
    
    return {
        "id": facture.id,
        "numero_facture": facture.numero_facture,
        "statut": "created"
    }


@router.get("/factures/{facture_id}", tags=["Facturation"])
def get_facture(request, facture_id: int):
    """Obtenir les détails d'une facture"""
    facture = get_object_or_404(Facture, id=facture_id)
    
    items = [
        {
            "id": item.id,
            "description": item.description,
            "type": item.type_ligne,
            "prix_unitaire": str(item.prix_unitaire),
            "quantite": item.quantite,
            "total": str(item.total)
        }
        for item in facture.lignes.all()
    ]
    
    paiements = [
        {
            "id": p.id,
            "montant": str(p.montant),
            "mode": p.get_mode_paiement_display(),
            "date": p.date_paiement.isoformat(),
            "reference": p.reference
        }
        for p in facture.paiements.all()
    ]
    
    return {
        "id": facture.id,
        "numero_facture": facture.numero_facture,
        "patient": f"{facture.patient.prenom} {facture.patient.nom}",
        "date_creation": facture.date_creation.isoformat(),
        "date_echeance": facture.date_echeance.isoformat(),
        "montant_total": str(facture.montant_total),
        "montant_apres_reduction": str(facture.montant_apres_reduction),
        "montant_restant": facture.montant_restant(),
        "statut": facture.statut,
        "items": items,
        "paiements": paiements,
        "notes": facture.notes
    }


@router.put("/factures/{facture_id}", tags=["Facturation"])
def update_facture(request, facture_id: int, payload: UpdateFactureSchema):
    """Modifier une facture"""
    facture = get_object_or_404(Facture, id=facture_id)
    
    if facture.statut == 'PAYEE':
        raise HttpError(400, "Impossible de modifier une facture payée")
    
    if payload.date_echeance:
        facture.date_echeance = datetime.strptime(payload.date_echeance, "%Y-%m-%d").date()
    
    if payload.notes is not None:
        facture.notes = payload.notes
    
    if payload.statut:
        facture.statut = payload.statut
    
    facture.save()
    
    return {"status": "updated", "id": facture.id}


@router.post("/factures/{facture_id}/paiements", tags=["Facturation"])
def add_paiement(request, facture_id: int, payload: PaiementSchema):
    """Enregistrer un paiement pour une facture"""
    facture = get_object_or_404(Facture, id=facture_id)
    
    if facture.montant_restant() <= 0:
        raise HttpError(400, "Cette facture est déjà entièrement payée")
    
    if payload.montant > facture.montant_restant():
        raise HttpError(400, f"Montant trop élevé. Restant: {facture.montant_restant()} FCFA")
    
    # Créer le paiement
    paiement = Paiement.objects.create(
        facture=facture,
        montant=payload.montant,
        mode_paiement=payload.mode_paiement,
        reference=payload.reference,
    )
    
    return {
        "status": "payment_recorded",
        "paiement_id": paiement.id,
        "montant": str(payload.montant),
        "nouveau_solde": facture.montant_restant(),
        "statut": facture.statut
    }


@router.get("/factures/{facture_id}/pdf", tags=["Facturation"])
def get_facture_pdf(request, facture_id: int):
    """Télécharger la facture en PDF avec logo et couleurs personnalisées"""
    facture = get_object_or_404(Facture, id=facture_id)
    params = ParametresSite.get_instance()
    
    # Créer le PDF
    buffer = BytesIO()
    doc = SimpleDocTemplate(buffer, pagesize=A4, topMargin=20*mm, bottomMargin=20*mm)
    styles = getSampleStyleSheet()
    story = []
    
    # Style personnalisé
    couleur = _safe_hex_color(params.couleur_primaire)
    title_style = ParagraphStyle(
        'CustomTitle',
        parent=styles['Heading1'],
        fontSize=24,
        textColor=couleur,
        alignment=TA_CENTER,
        spaceAfter=30
    )
    
    # Logo
    if params.logo and params.logo.path:
        try:
            img = Image(params.logo.path, width=50*mm, height=20*mm)
            img.hAlign = 'CENTER'
            story.append(img)
            story.append(Spacer(1, 10))
        except:
            pass
    
    # Titre
    story.append(Paragraph(f"FACTURE {facture.numero_facture}", title_style))
    story.append(Spacer(1, 10))
    
    # Informations établissement
    story.append(Paragraph(f"<b>{params.nom_site}</b>", styles['Normal']))
    story.append(Paragraph(params.adresse_siege, styles['Normal']))
    story.append(Paragraph(f"Tel: {params.telephone_contact} | Email: {params.email_contact}", styles['Normal']))
    story.append(Spacer(1, 20))
    
    # Informations patient
    story.append(Paragraph("<b>Facturé à :</b>", styles['Normal']))
    story.append(Paragraph(f"{facture.patient.nom} {facture.patient.prenom}", styles['Normal']))
    if facture.patient.telephone:
        story.append(Paragraph(f"Tel: {facture.patient.telephone}", styles['Normal']))
    story.append(Spacer(1, 20))
    
    # Dates
    data_dates = [
        ["Date d'émission", facture.date_creation.strftime('%d/%m/%Y')],
        ["Date d'échéance", facture.date_echeance.strftime('%d/%m/%Y')],
    ]
    table_dates = Table(data_dates, colWidths=[80*mm, 80*mm])
    table_dates.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (-1, -1), 'Helvetica'),
        ('FONTSIZE', (0, 0), (-1, -1), 10),
        ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
        ('BACKGROUND', (0, 0), (0, -1), colors.lightgrey),
    ]))
    story.append(table_dates)
    story.append(Spacer(1, 20))
    
    # Tableau des articles
    data = [['Description', 'Quantité', 'Prix unitaire', 'Total']]
    for item in facture.lignes.all():
        data.append([
            item.description,
            str(item.quantite),
            f"{item.prix_unitaire:,.0f} FCFA",
            f"{item.total:,.0f} FCFA"
        ])
    
    table = Table(data, colWidths=[70*mm, 30*mm, 50*mm, 50*mm])
    table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), couleur),
        ('TEXTCOLOR', (0, 0), (-1, 0), colors.white),
        ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, 0), 10),
        ('BOTTOMPADDING', (0, 0), (-1, 0), 8),
        ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
        ('ALIGN', (2, 1), (3, -1), 'RIGHT'),
    ]))
    story.append(table)
    story.append(Spacer(1, 20))
    
    # Totaux
    data_totaux = [
        ["Montant total", f"{facture.montant_total:,.0f} FCFA"],
    ]
    
    if facture.reduction_appliquee > 0:
        data_totaux.append(["Réduction appliquée", f"-{facture.reduction_appliquee:,.0f} FCFA"])
    
    data_totaux.append(["Montant après réduction", f"{facture.montant_apres_reduction:,.0f} FCFA"])
    
    total_paye = sum(p.montant for p in facture.paiements.all())
    if total_paye > 0:
        data_totaux.append(["Montant payé", f"{total_paye:,.0f} FCFA"])
        data_totaux.append(["Solde restant", f"{facture.montant_restant():,.0f} FCFA"])
    
    table_totaux = Table(data_totaux, colWidths=[100*mm, 60*mm])
    table_totaux.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (-1, -1), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, -1), 11),
        ('ALIGN', (1, 0), (1, -1), 'RIGHT'),
        ('BACKGROUND', (0, -1), (1, -1), couleur),
        ('TEXTCOLOR', (0, -1), (1, -1), colors.white),
    ]))
    story.append(table_totaux)
    story.append(Spacer(1, 30))
    
    # QR Code → page facture complète
    qr_url = facture_public_url(facture)
    qr = qrcode.QRCode(version=None, box_size=4, border=2)
    qr.add_data(qr_url)
    qr.make(fit=True)
    qr_img = qr.make_image(fill_color="black", back_color="white")
    
    qr_buffer = BytesIO()
    qr_img.save(qr_buffer, format='PNG')
    qr_buffer.seek(0)
    
    qr_image = Image(qr_buffer, width=40*mm, height=40*mm)
    qr_image.hAlign = 'CENTER'
    story.append(qr_image)
    story.append(Spacer(1, 6))
    story.append(Paragraph(
        'Scannez pour consulter cette facture en ligne',
        ParagraphStyle(
            'QrHint', parent=styles['Normal'],
            alignment=TA_CENTER, textColor=colors.grey, fontSize=8,
        ),
    ))
    
    # Footer
    if params.footer_texte:
        story.append(Paragraph(params.footer_texte, styles['Normal']))
    story.append(Paragraph("<font size=8>Merci de votre confiance</font>", styles['Normal']))
    
    # Générer le PDF
    doc.build(story)
    buffer.seek(0)
    
    return FileResponse(
        buffer,
        as_attachment=False,
        filename=f"FACTURE_{facture.numero_facture}.pdf",
        content_type='application/pdf',
    )