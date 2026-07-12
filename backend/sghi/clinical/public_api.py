"""API publique — frontend Vue & mobile (patients)."""

from datetime import datetime
from typing import List, Optional

from django.shortcuts import get_object_or_404
from django.db import transaction
from ninja import Router, Schema

from clinical.models import (
    Medecin,
    RendezVous,
    Patient,
    CommandePatient,
    LigneCommandePatient,
)
from pharmacy.models import ProduitPharmaceutique
from sghi.api_auth import get_request_user, get_user_role

router = Router(tags=["Public"], auth=None)


class MedecinPublicOut(Schema):
    id: int
    nom: str
    prenom: str
    specialite: str
    telephone: str
    email: str
    photo_url: Optional[str] = None
    est_visible_portail: bool = True


class RendezVousIn(Schema):
    medecin_id: int
    date_heure: datetime
    motif: str = ""


class LigneCommandeIn(Schema):
    produit_id: int
    quantite: int = 1


class CommandePatientIn(Schema):
    lignes: List[LigneCommandeIn]
    notes: str = ""


@router.get("/medecins", response=List[MedecinPublicOut])
def list_medecins_public(request, specialite: Optional[str] = None):
    # Admin unique : tout médecin actif en base apparaît sur web + mobile (sauf masquage explicite).
    qs = (
        Medecin.objects.select_related("user")
        .filter(
            user__is_active=True,
        )
        .exclude(est_visible_portail=False)
    )
    if specialite:
        qs = qs.filter(specialite__icontains=specialite)
    out = []
    for m in qs:
        photo_url = None
        if m.photo:
            photo_url = request.build_absolute_uri(m.photo.url)
        out.append(
            {
                "id": m.id,
                "nom": m.user.last_name,
                "prenom": m.user.first_name,
                "specialite": m.specialite,
                "telephone": m.telephone,
                "email": m.email,
                "photo_url": photo_url,
                "est_visible_portail": m.est_visible_portail,
            }
        )
    return out


@router.get("/specialites")
def list_specialites(request):
    specs = (
        Medecin.objects.values_list("specialite", flat=True)
        .distinct()
        .order_by("specialite")
    )
    return {"specialites": list(specs)}


@router.get("/stats")
def public_stats(request):
    """Chiffres clés agrégés pour la page d'accueil — aucune donnée individuelle,
    uniquement des comptages globaux (pas de fuite d'information patient)."""
    from clinical.models import Service

    return {
        "patients_suivis": Patient.objects.count(),
        "medecins_actifs": Medecin.objects.filter(user__is_active=True).exclude(est_visible_portail=False).count(),
        "specialites": Medecin.objects.values_list("specialite", flat=True).distinct().count(),
        "services": Service.objects.count(),
    }


@router.get("/medecins/{medecin_id}/creneaux")
def creneaux_disponibles(request, medecin_id: int, date: str):
    """Créneaux RDV basés sur disponibilités médecin (CdC mobile)."""
    from datetime import datetime, timedelta
    from clinical.models import DisponibiliteMedecin, RendezVous

    medecin = get_object_or_404(Medecin, id=medecin_id)
    try:
        day = datetime.strptime(date, "%Y-%m-%d").date()
    except ValueError:
        return {"success": False, "error": "Format date YYYY-MM-DD"}
    dow = day.weekday()
    dispos = DisponibiliteMedecin.objects.filter(medecin=medecin, jour_semaine=dow)
    creneaux = []
    for d in dispos:
        start = datetime.combine(day, d.heure_debut)
        end = datetime.combine(day, d.heure_fin)
        slot = timedelta(minutes=d.duree_rdv_minutes)
        cur = start
        while cur + slot <= end:
            occupe = RendezVous.objects.filter(
                medecin=medecin,
                date_heure=cur,
                statut__in=["DEMANDE", "CONFIRME"],
            ).exists()
            if not occupe:
                creneaux.append(cur.isoformat())
            cur += slot
    return {"medecin_id": medecin_id, "date": date, "creneaux": creneaux}


@router.get("/pharmacie/produits")
def list_produits_public(request):
    produits = ProduitPharmaceutique.objects.filter(
        est_actif=True, quantite_stock__gt=0
    )
    return [
        {
            "id": p.id,
            "nom": p.nom,
            "categorie": p.categorie,
            "prix_vente": float(p.prix_vente),
            "quantite_stock": p.quantite_stock,
            "necessite_ordonnance": p.necessite_ordonnance,
        }
        for p in produits
    ]


@router.post("/rendez-vous")
@transaction.atomic
def create_rendez_vous(request, payload: RendezVousIn):
    user = get_request_user(request)
    if not user:
        return {"success": False, "error": "Connexion requise"}
    profile = getattr(user, "patient_profile", None)
    if not profile:
        return {"success": False, "error": "Compte patient requis"}
    medecin = get_object_or_404(Medecin, id=payload.medecin_id)
    rdv = RendezVous.objects.create(
        patient=profile,
        medecin=medecin,
        date_heure=payload.date_heure,
        motif=payload.motif,
    )
    email_sent = False
    try:
        from clinical.rdv_notifications import notifier_rdv
        notifier_rdv(rdv, "demande")
        email_sent = True
    except Exception:
        pass
    return {
        "success": True,
        "id": rdv.id,
        "message": "Rendez-vous demandé avec succès" + (" — un email de confirmation vous a été envoyé" if email_sent else ""),
    }


@router.get("/rendez-vous/mes")
def mes_rendez_vous(request):
    user = get_request_user(request)
    profile = getattr(user, "patient_profile", None) if user else None
    if not profile:
        return []
    return [
        {
            "id": r.id,
            "medecin": f"Dr {r.medecin.user.last_name} {r.medecin.user.first_name}",
            "specialite": r.medecin.specialite,
            "date_heure": r.date_heure.isoformat(),
            "statut": r.statut,
            "motif": r.motif,
        }
        for r in RendezVous.objects.filter(patient=profile).select_related(
            "medecin__user"
        )
    ]


@router.post("/pharmacie/commandes")
@transaction.atomic
def create_commande_patient(request, payload: CommandePatientIn):
    user = get_request_user(request)
    profile = getattr(user, "patient_profile", None) if user else None
    if not profile:
        return {"success": False, "error": "Compte patient requis"}
    if not payload.lignes:
        return {"success": False, "error": "Panier vide"}

    # Validation: Vérifier que le patient a une ordonnance valide avant de passer à la caisse
    from clinical.models import Prescription

    prescription_exists = Prescription.objects.filter(
        hospitalisation__patient=profile, statut="VALIDEE"
    ).exists()

    if not prescription_exists:
        return {
            "success": False,
            "error": "Le patient doit avoir reçu une ordonnance validée avant de passer à la caisse du pharmacien",
        }

    commande = CommandePatient.objects.create(patient=profile, notes=payload.notes)
    for ligne in payload.lignes:
        produit = get_object_or_404(ProduitPharmaceutique, id=ligne.produit_id)
        if produit.quantite_stock < ligne.quantite:
            commande.delete()
            return {"success": False, "error": f"Stock insuffisant pour {produit.nom}"}
        LigneCommandePatient.objects.create(
            commande=commande, produit=produit, quantite=ligne.quantite
        )
    return {"success": True, "commande_id": commande.id}


@router.get("/pharmacie/commandes/mes")
def mes_commandes(request):
    user = get_request_user(request)
    profile = getattr(user, "patient_profile", None) if user else None
    if not profile:
        return []
    result = []
    for c in (
        CommandePatient.objects.filter(patient=profile)
        .select_related("facture")
        .prefetch_related("lignes__produit")
    ):
        result.append(
            {
                "id": c.id,
                "statut": c.statut,
                "created_at": c.created_at.isoformat(),
                "montant_total": c.montant_total,
                "motif_annulation": c.motif_annulation or "",
                "facture_id": c.facture_id,
                "numero_facture": c.facture.numero_facture if c.facture_id else None,
                "lignes": [
                    {
                        "produit": l.produit.nom,
                        "quantite": l.quantite,
                        "prix_unitaire": float(l.produit.prix_vente),
                        "sous_total": l.sous_total,
                    }
                    for l in c.lignes.all()
                ],
            }
        )
    return result


@router.get("/examens/mes")
def mes_examens_labo(request):
    """Résultats labo publiés pour le patient connecté."""
    user = get_request_user(request)
    profile = getattr(user, "patient_profile", None) if user else None
    if not profile:
        return []
    from laboratory.models import Examen, ResultatExamen

    examens = (
        Examen.objects.filter(
            patient=profile,
            statut="PUBLIE",
        )
        .select_related("type_examen", "medecin__user")
        .order_by("-date_prescription")
    )
    out = []
    for e in examens:
        res = ResultatExamen.objects.filter(examen=e).first()
        out.append(
            {
                "id": e.id,
                "type_examen": e.type_examen.nom,
                "medecin": f"Dr {e.medecin.user.last_name}",
                "date_prescription": e.date_prescription.isoformat(),
                "date_resultat": e.date_resultat.isoformat()
                if e.date_resultat
                else None,
                "statut": e.statut,
                "resultat": res.resultat if res else "",
                "commentaire": res.commentaire if res else "",
                "pdf_url": f"/api/laboratory/examens/{e.id}/pdf",
            }
        )
    return out


class ContactMessageIn(Schema):
    nom: str
    telephone: str
    email: Optional[str] = ""
    sujet: str
    message: str


@router.post("/contact", auth=None)
def envoyer_contact(request, payload: ContactMessageIn):
    """Formulaire contact public — notification email si configuré."""
    from clinical.models import ParametresSite
    from django.core.mail import send_mail
    from django.conf import settings as dj_settings

    site = ParametresSite.get_instance()
    to_email = site.email_contact or getattr(dj_settings, "DEFAULT_FROM_EMAIL", None)
    body = (
        f"Contact site {site.nom_site}\n\n"
        f"Nom: {payload.nom}\n"
        f"Téléphone: {payload.telephone}\n"
        f"Email: {payload.email or '—'}\n"
        f"Sujet: {payload.sujet}\n\n"
        f"{payload.message}"
    )
    if to_email:
        try:
            send_mail(
                subject=f"[{site.nom_site}] {payload.sujet}",
                message=body,
                from_email=to_email,
                recipient_list=[to_email],
                fail_silently=True,
            )
        except Exception:
            pass
    return {"success": True, "message": "Votre message a bien été enregistré."}
