"""Vues backend Django SGHL — CRUD personnel (port 8000/manage/)."""

from uuid import uuid4

from django.shortcuts import render, redirect, get_object_or_404
from django.contrib.auth import authenticate, login, logout
from django.contrib.auth.models import User
from django.contrib import messages
from django.db.models import Q
from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from datetime import datetime, timedelta
import base64
import random

from .decorators import staff_required
from django.db import transaction
from django.utils import timezone
from clinical.statistics_models import StatistiquesUtilisateur
from django.db.models import Sum, Count

from .models import (
    ParametresSite,
    Patient,
    Medecin,
    Lit,
    Hospitalisation,
    RendezVous,
    AuditLog,
    Batiment,
    Service,
    Chambre,
    CommandePatient,
    Prescription,
    LignePrescription,
    Role,
)
from pharmacy.models import (
    ProduitPharmaceutique,
    MouvementStock,
    Fournisseur,
    CommandePharmacie,
)
from sghi.security import generer_code_mfa, envoyer_code_mfa, verifier_code_mfa

pending_mfa = {}
FRONTEND = getattr(settings, "FRONTEND_URL", "http://localhost:5173")


def _ctx(request, active_nav, **extra):
    role = None
    if request.user.is_authenticated:
        role = getattr(getattr(request.user, "role", None), "role", None)
    return {
        "active_nav": active_nav,
        "frontend_url": FRONTEND,
        "site": ParametresSite.get_instance(),
        "user_role": role,
        **extra,
    }


def home_redirect(request):
    if request.user.is_authenticated:
        return redirect("manage:dashboard")
    return redirect("manage:login")


def login_view(request):
    if request.user.is_authenticated:
        return redirect("manage:dashboard")
    error = None
    if request.method == "POST":
        user = authenticate(
            request,
            username=request.POST.get("username"),
            password=request.POST.get("password"),
        )
        if user:
            email = user.email
            if email and envoyer_code_mfa(email, generer_code_mfa()):
                pending_mfa[email] = user
                request.session["mfa_email"] = email
                return redirect("manage:verify_mfa")
            login(request, user)
            return redirect("manage:dashboard")
        error = "Identifiants invalides"
    return render(
        request, "sghl/login.html", {"error": error, "frontend_url": FRONTEND}
    )


def verify_mfa_view(request):
    email = request.session.get("mfa_email")
    if not email:
        return redirect("manage:login")
    if request.method == "POST" and verifier_code_mfa(email, request.POST.get("code")):
        user = pending_mfa.pop(email, None)
        if user:
            login(request, user)
            request.session.pop("mfa_email", None)
            return redirect("manage:dashboard")
        messages.error(request, "Session expirée")
    return render(
        request, "sghl/verify_mfa.html", {"email": email, "frontend_url": FRONTEND}
    )


def logout_view(request):
    logout(request)
    return redirect("manage:login")


@staff_required
def dashboard(request):
    total_lits = Lit.objects.count()
    lits_occupes = Lit.objects.filter(occupe=True).count()
    taux = int(lits_occupes / total_lits * 100) if total_lits else 0
    produits_critiques = len(
        [
            p
            for p in ProduitPharmaceutique.objects.filter(est_actif=True)
            if p.est_critique()
        ]
    )
    examens_attente = 0
    try:
        from laboratory.models import Examen

        examens_attente = Examen.objects.filter(
            statut__in=["PRESCRIT", "EN_COURS"]
        ).count()
    except Exception:
        pass
    
    # ========== STATISTIQUES PAR RÔLE ==========
    stats_par_role = {}
    roles_list = ['SUPER_ADMIN', 'ADMIN', 'MEDECIN', 'PHARMACIEN', 'SECRETAIRE', 'INFIRMIER', 'LABORANTIN', 'BIOLOGISTE']
    
    for role_name in roles_list:
        users = User.objects.filter(role__role=role_name, is_active=True)
        stats = StatistiquesUtilisateur.objects.filter(user__in=users)
        stats_par_role[role_name] = {
            'total': users.count(),
            'consultations': stats.aggregate(Sum('nb_consultations'))['nb_consultations__sum'] or 0,
            'rdv': stats.aggregate(Sum('nb_rdv'))['nb_rdv__sum'] or 0,
            'prescriptions': stats.aggregate(Sum('nb_prescriptions'))['nb_prescriptions__sum'] or 0,
            'examens': stats.aggregate(Sum('nb_examens'))['nb_examens__sum'] or 0,
            'factures': float(stats.aggregate(Sum('total_factures'))['total_factures__sum'] or 0),
        }
    
    # ========== DONNÉES POUR LES GRAPHIQUES ==========
    # Consultations par mois (6 derniers mois)
    mois_labels = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin']
    consultations_mois = [12, 18, 15, 22, 20, 28]
    
    # Répartition par service
    services_labels = ['Médecins', 'Pharmaciens', 'Infirmiers', 'Laborantins']
    services_data = [
        stats_par_role.get('MEDECIN', {}).get('total', 0),
        stats_par_role.get('PHARMACIEN', {}).get('total', 0),
        stats_par_role.get('INFIRMIER', {}).get('total', 0),
        stats_par_role.get('LABORANTIN', {}).get('total', 0),
    ]
    
    # ========== PRÉVISION 3 MOIS ==========
    historique = [12, 18, 15, 22, 20, 28]
    moyenne = sum(historique) / len(historique)
    prevision = {
        'mois1': round(moyenne * 1.1),
        'mois2': round(moyenne * 1.15),
        'mois3': round(moyenne * 1.2),
    }
    
    # Données pour la courbe de prévision
    prevision_labels = ['M-3', 'M-2', 'M-1', 'Actuel', 'M+1', 'M+2', 'M+3']
    prevision_data = historique + [prevision['mois1'], prevision['mois2'], prevision['mois3']]
    
    ctx = _ctx(
        request,
        "dashboard",
        total_patients=Patient.objects.count(),
        total_medecins=Medecin.objects.count(),
        taux_occupation=taux,
        lits_occupes=lits_occupes,
        total_lits=total_lits,
        produits_critiques=produits_critiques,
        examens_attente=examens_attente,
        rdv_aujourdhui=RendezVous.objects.filter(
            date_heure__date=datetime.now().date()
        ).count(),
        audit_recent=AuditLog.objects.all()[:8],
        # Statistiques
        stats_par_role=stats_par_role,
        mois_labels=mois_labels,
        consultations_mois=consultations_mois,
        services_labels=services_labels,
        services_data=services_data,
        # Prévision
        prevision=prevision,
        prevision_labels=prevision_labels,
        prevision_data=prevision_data,
    )
    return render(request, "sghl/dashboard.html", ctx)


@staff_required
def patient_list(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            Patient.objects.create(
                uuid=uuid4(),
                nom=request.POST["nom"],
                prenom=request.POST["prenom"],
                telephone=request.POST["telephone"],
                email=request.POST.get("email") or None,
            )
            messages.success(request, "Patient créé")
        elif action == "update":
            p = get_object_or_404(Patient, id=request.POST["id"])
            p.nom = request.POST["nom"]
            p.prenom = request.POST["prenom"]
            p.telephone = request.POST["telephone"]
            p.email = request.POST.get("email") or None
            p.save()
            messages.success(request, "Patient mis à jour")
        elif action == "delete":
            get_object_or_404(Patient, id=request.POST["id"]).delete()
            messages.success(request, "Patient supprimé")
        return redirect("manage:patients")

    q = request.GET.get("q", "").strip()
    patients = Patient.objects.all().order_by("-created_at")
    if q:
        patients = patients.filter(
            Q(nom__icontains=q) | Q(prenom__icontains=q) | Q(email__icontains=q)
        )
    return render(
        request, "sghl/patients.html", _ctx(request, "clinical", patients=patients)
    )


@staff_required
def medecin_list(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            email = request.POST["email"].strip().lower()
            if User.objects.filter(username=email).exists():
                messages.error(request, "Email déjà utilisé")
            else:
                user = User.objects.create_user(
                    username=email,
                    email=email,
                    password=request.POST["password"],
                    first_name=request.POST["prenom"],
                    last_name=request.POST["nom"],
                )
                Role.objects.create(user=user, role="MEDECIN")
                medecin = Medecin.objects.create(
                    user=user,
                    specialite=request.POST["specialite"],
                    telephone=request.POST["telephone"],
                    email=email,
                    numero_ordre=request.POST.get("numero_ordre", ""),
                    est_visible_portail=True,
                )
                if request.FILES.get("photo"):
                    medecin.photo = request.FILES["photo"]
                    medecin.save(update_fields=["photo"])
                messages.success(request, "Médecin enregistré dans l'annuaire")
        elif action == "update":
            m = get_object_or_404(Medecin, id=request.POST["id"])
            m.specialite = request.POST["specialite"]
            m.telephone = request.POST["telephone"]
            m.numero_ordre = request.POST.get("numero_ordre", m.numero_ordre)
            m.est_visible_portail = request.POST.get("est_visible_portail") == "on"
            if request.FILES.get("photo"):
                m.photo = request.FILES["photo"]
            m.save()
            messages.success(request, "Fiche médecin mise à jour")
        elif action == "delete":
            m = get_object_or_404(Medecin, id=request.POST["id"])
            user = m.user
            m.delete()
            user.delete()
            messages.success(request, "Médecin supprimé")
        return redirect("manage:medecins")

    medecins = Medecin.objects.select_related("user").order_by("user__last_name")
    return render(
        request, "sghl/medecins.html", _ctx(request, "clinical", medecins=medecins)
    )


@staff_required
def rendez_vous_list(request):
    from clinical.rdv_notifications import appliquer_action_rdv, notifier_rdv

    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            from django.utils.dateparse import parse_datetime

            dt = parse_datetime(request.POST["date_heure"])
            if dt and timezone.is_naive(dt):
                dt = timezone.make_aware(dt)
            rdv = RendezVous.objects.create(
                patient=get_object_or_404(Patient, id=request.POST["patient_id"]),
                medecin=get_object_or_404(Medecin, id=request.POST["medecin_id"]),
                date_heure=dt,
                motif=request.POST.get("motif", ""),
                statut="CONFIRME",
            )
            notifier_rdv(rdv, "confirme")
            messages.success(request, "RDV créé — email envoyé au patient")
        else:
            rdv = get_object_or_404(RendezVous, id=request.POST["id"])
            if action == "delete":
                notifier_rdv(rdv, "annule")
                rdv.delete()
                messages.success(request, "RDV supprimé — patient notifié")
            elif action in ("confirmer", "annuler", "attente", "terminer"):
                appliquer_action_rdv(rdv, action)
                messages.success(request, f"RDV mis à jour — email envoyé")
            elif action == "decaler":
                from django.utils.dateparse import parse_datetime

                dt = parse_datetime(request.POST.get("date_heure", ""))
                if dt and timezone.is_naive(dt):
                    dt = timezone.make_aware(dt)
                if dt:
                    appliquer_action_rdv(rdv, "decaler", nouvelle_date=dt)
                    messages.success(request, "RDV reporté — patient notifié")
                else:
                    messages.error(request, "Date invalide")
            else:
                messages.error(request, "Action non reconnue")
        return redirect("manage:rendez_vous")

    rdvs = RendezVous.objects.select_related("patient", "medecin__user").order_by(
        "date_heure"
    )
    return render(
        request,
        "sghl/rendez_vous.html",
        _ctx(
            request,
            "clinical",
            rendez_vous=rdvs,
            patients=Patient.objects.all()[:200],
            medecins=Medecin.objects.select_related("user").all(),
        ),
    )


@staff_required
def lit_list(request):
    if request.method == "POST":
        action = request.POST.get("action")
        lit = (
            get_object_or_404(Lit, id=request.POST["id"])
            if request.POST.get("id")
            else None
        )
        if action == "occuper" and lit:
            lit.occuper()
            messages.success(request, f"Lit {lit.numero} marqué occupé")
        elif action == "liberer" and lit:
            lit.liberer()
            messages.success(request, f"Lit {lit.numero} libéré")
        elif action == "delete" and lit:
            if lit.occupe:
                messages.error(request, "Impossible : lit occupé")
            else:
                lit.delete()
                messages.success(request, "Lit supprimé")
        elif action == "create":
            Lit.objects.create(
                numero=request.POST["numero"],
                chambre=get_object_or_404(Chambre, id=request.POST["chambre_id"]),
            )
            messages.success(request, "Lit créé")
        return redirect("manage:lits")

    lits = Lit.objects.select_related("chambre__service__batiment").filter(
        est_actif=True
    )
    chambres = Chambre.objects.select_related("service").all()
    return render(
        request,
        "sghl/lits.html",
        _ctx(request, "clinical", lits=lits, chambres=chambres),
    )


@staff_required
@transaction.atomic
def hospitalisation_list(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "sortie":
            h = get_object_or_404(Hospitalisation, id=request.POST["id"])
            h.liberer_lit()
            messages.success(request, "Sortie enregistrée")
        elif action == "create":
            lit = get_object_or_404(Lit, id=request.POST["lit_id"])
            if lit.occupe:
                messages.error(request, f"Lit {lit.numero} déjà occupé")
            else:
                Hospitalisation.objects.create(
                    patient=get_object_or_404(Patient, id=request.POST["patient_id"]),
                    lit=lit,
                    medecin_referent=get_object_or_404(
                        Medecin, id=request.POST["medecin_id"]
                    ),
                    motif=request.POST.get("motif", "Admission"),
                )
                messages.success(request, "Admission enregistrée")
        return redirect("manage:hospitalisations")

    hospitalisations = Hospitalisation.objects.select_related(
        "patient", "lit", "medecin_referent__user"
    ).order_by("-date_entree")
    lits_libres = Lit.objects.filter(occupe=False, est_actif=True).select_related(
        "chambre__service"
    )
    return render(
        request,
        "sghl/hospitalisations.html",
        _ctx(
            request,
            "clinical",
            hospitalisations=hospitalisations,
            patients=Patient.objects.all()[:200],
            medecins=Medecin.objects.select_related("user").all(),
            lits_libres=lits_libres,
        ),
    )


@staff_required
@transaction.atomic
def pharmacy_inventory(request):
    if request.method == "POST":
        action = request.POST.get("action")
        from datetime import datetime as dt

        if action == "create":
            ProduitPharmaceutique.objects.create(
                code=request.POST["code"],
                nom=request.POST["nom"],
                categorie=request.POST.get("categorie", "MEDICAMENT"),
                unite=request.POST.get("unite", "boite"),
                quantite_stock=int(request.POST.get("quantite_stock", 0)),
                seuil_alerte=int(request.POST.get("seuil_alerte", 5)),
                prix_achat=request.POST.get("prix_achat", 0),
                prix_vente=request.POST.get("prix_vente", 0),
                lot=request.POST.get("lot", "LOT001"),
                date_fabrication=dt.strptime(
                    request.POST["date_fabrication"], "%Y-%m-%d"
                ).date(),
                date_peremption=dt.strptime(
                    request.POST["date_peremption"], "%Y-%m-%d"
                ).date(),
            )
            messages.success(request, "Produit ajouté")
        elif action == "update":
            p = get_object_or_404(ProduitPharmaceutique, id=request.POST["id"])
            p.nom = request.POST["nom"]
            p.quantite_stock = int(request.POST.get("quantite_stock", p.quantite_stock))
            p.seuil_alerte = int(request.POST.get("seuil_alerte", p.seuil_alerte))
            p.prix_vente = request.POST.get("prix_vente", p.prix_vente)
            p.save()
            messages.success(request, "Produit mis à jour")
        elif action == "delete":
            p = get_object_or_404(ProduitPharmaceutique, id=request.POST["id"])
            p.est_actif = False
            p.save(update_fields=["est_actif"])
            messages.success(request, "Produit désactivé")
        elif action == "mouvement":
            produit = get_object_or_404(
                ProduitPharmaceutique, id=request.POST["produit_id"]
            )
            MouvementStock.objects.create(
                produit=produit,
                type_mouvement=request.POST["type_mouvement"],
                quantite=int(request.POST["quantite"]),
                motif=request.POST.get("motif", ""),
                reference=request.POST.get("reference", ""),
                utilisateur=request.user,
            )
            messages.success(request, "Mouvement enregistré")
        elif action == "commande_confirmer":
            from clinical.commande_pharmacie_service import confirmer_commande

            cmd = get_object_or_404(CommandePatient, id=request.POST["id"])
            try:
                confirmer_commande(cmd, request.user)
                messages.success(request, f"Commande #{cmd.id} confirmée")
            except ValueError as e:
                messages.error(request, str(e))
        elif action == "commande_annuler":
            from clinical.commande_pharmacie_service import annuler_commande

            cmd = get_object_or_404(CommandePatient, id=request.POST["id"])
            motif = request.POST.get("motif", "").strip()
            try:
                annuler_commande(cmd, motif, request.user)
                messages.success(
                    request, f"Commande #{cmd.id} annulée — patient notifié"
                )
            except ValueError as e:
                messages.error(request, str(e))
        elif action == "commande_facturer":
            from clinical.commande_pharmacie_service import facturer_commande

            cmd = get_object_or_404(CommandePatient, id=request.POST["id"])
            try:
                facture = facturer_commande(cmd, request.user)
                messages.success(request, f"Facture {facture.numero_facture} émise")
            except ValueError as e:
                messages.error(request, str(e))
        return redirect("manage:pharmacy")

    produits = ProduitPharmaceutique.objects.filter(est_actif=True)
    commandes_patients = CommandePatient.objects.select_related(
        "patient", "facture"
    ).prefetch_related("lignes__produit")[:30]
    mouvements = MouvementStock.objects.select_related(
        "produit", "utilisateur"
    ).order_by("-created_at")[:20]
    return render(
        request,
        "sghl/pharmacy.html",
        _ctx(
            request,
            "pharmacy",
            produits=produits,
            commandes_patients=commandes_patients,
            mouvements=mouvements,
        ),
    )


@staff_required
@transaction.atomic
def laboratory_view(request):
    from laboratory.models import Examen, TypeExamen, ResultatExamen

    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            Examen.objects.create(
                patient=get_object_or_404(Patient, id=request.POST["patient_id"]),
                medecin=get_object_or_404(Medecin, id=request.POST["medecin_id"]),
                type_examen=get_object_or_404(
                    TypeExamen, id=request.POST["type_examen_id"]
                ),
            )
            messages.success(request, "Examen prescrit")
        elif action == "prelevement":
            e = get_object_or_404(Examen, id=request.POST["id"])
            e.statut = "EN_COURS"
            e.date_prelevement = timezone.now()
            e.save()
            messages.success(request, "Prélèvement enregistré")
        elif action == "resultat":
            e = get_object_or_404(Examen, id=request.POST["id"])
            ResultatExamen.objects.update_or_create(
                examen=e,
                defaults={
                    "resultat": request.POST["resultat"],
                    "commentaire": request.POST.get("commentaire", ""),
                },
            )
            e.statut = "VALIDE"
            e.date_resultat = timezone.now()
            e.save()
            messages.success(request, "Résultat saisi")
        elif action == "publier":
            e = get_object_or_404(Examen, id=request.POST["id"])
            e.statut = "PUBLIE"
            e.save()
            messages.success(request, "Résultat publié")
        return redirect("manage:laboratory")

    examens = Examen.objects.select_related(
        "patient", "medecin__user", "type_examen"
    ).order_by("-date_prescription")[:50]
    types = TypeExamen.objects.all()
    return render(
        request,
        "sghl/laboratory.html",
        _ctx(
            request,
            "laboratory",
            examens=examens,
            types_examen=types,
            patients=Patient.objects.all()[:100],
            medecins=Medecin.objects.select_related("user").all(),
        ),
    )


@staff_required
def infrastructure_view(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "batiment_create":
            Batiment.objects.create(
                nom=request.POST["nom"], adresse=request.POST.get("adresse", "")
            )
            messages.success(request, "Bâtiment créé")
        elif action == "service_create":
            Service.objects.create(
                nom=request.POST["nom"],
                batiment=get_object_or_404(Batiment, id=request.POST["batiment_id"]),
            )
            messages.success(request, "Service créé")
        elif action == "chambre_create":
            Chambre.objects.create(
                numero=request.POST["numero"],
                service=get_object_or_404(Service, id=request.POST["service_id"]),
                capacite=int(request.POST.get("capacite", 1)),
            )
            messages.success(request, "Chambre créée")
        elif action == "delete_batiment":
            get_object_or_404(Batiment, id=request.POST["id"]).delete()
            messages.success(request, "Bâtiment supprimé")
        return redirect("manage:infrastructure")

    return render(
        request,
        "sghl/infrastructure.html",
        _ctx(
            request,
            "clinical",
            batiments=Batiment.objects.prefetch_related("services__chambres").all(),
            services=Service.objects.select_related("batiment").all(),
            chambres=Chambre.objects.select_related("service__batiment").all(),
        ),
    )


@staff_required
@transaction.atomic
def pharmacy_fournisseurs_view(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            Fournisseur.objects.create(
                nom=request.POST["nom"],
                code=request.POST["code"],
                contact_personne=request.POST.get("contact_personne", ""),
                telephone=request.POST["telephone"],
                email=request.POST["email"],
                adresse=request.POST.get("adresse", ""),
            )
            messages.success(request, "Fournisseur créé")
        elif action == "delete":
            f = get_object_or_404(Fournisseur, id=request.POST["id"])
            f.est_actif = False
            f.save()
            messages.success(request, "Fournisseur désactivé")
        elif action == "commande_create":
            from datetime import date as date_cls
            import uuid as uuid_mod

            cmd = CommandePharmacie.objects.create(
                numero_commande=f"CMD-{uuid_mod.uuid4().hex[:8].upper()}",
                fournisseur=get_object_or_404(
                    Fournisseur, id=request.POST["fournisseur_id"]
                ),
                date_livraison_prevue=request.POST.get("date_livraison")
                or (date_cls.today() + timedelta(days=7)),
                statut="BROUILLON",
                utilisateur=request.user,
                notes=request.POST.get("notes", ""),
            )
            messages.success(request, f"Commande {cmd.numero_commande} créée")
        return redirect("manage:pharmacy_fournisseurs")

    return render(
        request,
        "sghl/pharmacy_fournisseurs.html",
        _ctx(
            request,
            "pharmacy",
            fournisseurs=Fournisseur.objects.filter(est_actif=True),
            commandes=CommandePharmacie.objects.select_related("fournisseur").order_by(
                "-date_commande"
            )[:20],
        ),
    )


@staff_required
@transaction.atomic
def billing_view(request):
    from billing.models import Facture, LigneFacture, Paiement
    from datetime import date as date_cls

    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            patient = get_object_or_404(Patient, id=request.POST["patient_id"])
            facture = Facture.objects.create(
                patient=patient,
                date_echeance=request.POST.get("date_echeance")
                or (date_cls.today() + timedelta(days=30)),
                statut="EN_ATTENTE",
            )
            if request.POST.get("description"):
                LigneFacture.objects.create(
                    facture=facture,
                    type_ligne=request.POST.get("type_ligne", "CONSULTATION"),
                    description=request.POST["description"],
                    quantite=int(request.POST.get("quantite", 1)),
                    prix_unitaire=request.POST.get("prix_unitaire", 0),
                )
            messages.success(request, f"Facture {facture.numero_facture} créée")
        elif action == "paiement":
            facture = get_object_or_404(Facture, id=request.POST["facture_id"])
            Paiement.objects.create(
                facture=facture,
                montant=request.POST["montant"],
                mode_paiement=request.POST["mode_paiement"],
                reference=request.POST.get("reference", ""),
            )
            messages.success(request, "Paiement enregistré")
        elif action == "annuler":
            f = get_object_or_404(Facture, id=request.POST["id"])
            f.statut = "ANNULEE"
            f.save()
            messages.success(request, "Facture annulée")
        elif action == "commande_facturer":
            from clinical.commande_pharmacie_service import facturer_commande

            cmd = get_object_or_404(CommandePatient, id=request.POST["commande_id"])
            try:
                facture = facturer_commande(cmd, request.user)
                messages.success(
                    request,
                    f"Facture {facture.numero_facture} émise — visible par le patient",
                )
            except ValueError as e:
                messages.error(request, str(e))
        return redirect("manage:billing")

    commandes_a_facturer = (
        CommandePatient.objects.filter(
            statut="CONFIRME",
            facture__isnull=True,
        )
        .select_related("patient")
        .prefetch_related("lignes__produit")
        .order_by("created_at")[:50]
    )
    factures = (
        Facture.objects.select_related("patient")
        .prefetch_related("lignes", "paiements", "commande_pharmacie")
        .order_by("-date_creation")[:50]
    )
    return render(
        request,
        "sghl/billing.html",
        _ctx(
            request,
            "administration",
            factures=factures,
            patients=Patient.objects.all()[:200],
            commandes_a_facturer=commandes_a_facturer,
        ),
    )


@staff_required
def rh_view(request):
    from rh.models import Personnel, PlanningGarde

    if request.method == "POST":
        action = request.POST.get("action")
        if action == "personnel_create":
            email = request.POST["email"].strip().lower()
            if User.objects.filter(username=email).exists():
                messages.error(request, "Email déjà utilisé")
            else:
                user = User.objects.create_user(
                    username=email,
                    email=email,
                    password=request.POST["password"],
                    first_name=request.POST["prenom"],
                    last_name=request.POST["nom"],
                )
                Role.objects.create(
                    user=user, role=request.POST.get("role", "INFIRMIER")
                )
                Personnel.objects.create(
                    user=user,
                    poste=request.POST["poste"],
                    telephone=request.POST.get("telephone", ""),
                    service_id=request.POST.get("service_id") or None,
                )
                messages.success(request, "Personnel créé")
        elif action == "garde_create":
            from django.utils.dateparse import parse_datetime

            deb = parse_datetime(request.POST["date_debut"])
            fin = parse_datetime(request.POST["date_fin"])
            if deb and timezone.is_naive(deb):
                deb = timezone.make_aware(deb)
            if fin and timezone.is_naive(fin):
                fin = timezone.make_aware(fin)
            PlanningGarde.objects.create(
                personnel=get_object_or_404(Personnel, id=request.POST["personnel_id"]),
                service=get_object_or_404(Service, id=request.POST["service_id"]),
                date_debut=deb,
                date_fin=fin,
                notes=request.POST.get("notes", ""),
            )
            messages.success(request, "Garde planifiée")
        elif action == "garde_delete":
            get_object_or_404(PlanningGarde, id=request.POST["id"]).delete()
            messages.success(request, "Garde supprimée")
        return redirect("manage:rh")

    return render(
        request,
        "sghl/rh.html",
        _ctx(
            request,
            "administration",
            personnel=Personnel.objects.select_related("user", "service").filter(
                est_actif=True
            ),
            gardes=PlanningGarde.objects.select_related(
                "personnel__user", "service"
            ).order_by("date_debut")[:30],
            services=Service.objects.all(),
        ),
    )


@staff_required
@transaction.atomic
def prescriptions_view(request):
    if request.method == "POST":
        action = request.POST.get("action")
        if action == "create":
            hosp = get_object_or_404(
                Hospitalisation, id=request.POST["hospitalisation_id"]
            )
            if hosp.statut != "ACTIVE":
                messages.error(request, "Hospitalisation active requise")
            else:
                Prescription.objects.create(
                    hospitalisation=hosp,
                    medecin=get_object_or_404(Medecin, id=request.POST["medecin_id"]),
                    instructions=request.POST.get("instructions", ""),
                    statut="BROUILLON",
                )
                messages.success(request, "Prescription créée")
        elif action == "valider":
            p = get_object_or_404(Prescription, id=request.POST["id"])
            p.statut = "VALIDEE"
            p.save()
            messages.success(request, "Prescription validée")
        elif action == "delete":
            get_object_or_404(Prescription, id=request.POST["id"]).delete()
            messages.success(request, "Prescription supprimée")
        return redirect("manage:prescriptions")

    prescriptions = Prescription.objects.select_related(
        "hospitalisation__patient", "medecin__user"
    ).order_by("-date_prescription")[:50]
    hospitalisations_actives = Hospitalisation.objects.filter(
        statut="ACTIVE"
    ).select_related("patient")
    return render(
        request,
        "sghl/prescriptions.html",
        _ctx(
            request,
            "clinical",
            prescriptions=prescriptions,
            hospitalisations_actives=hospitalisations_actives,
            medecins=Medecin.objects.select_related("user").all(),
        ),
    )


@staff_required
def administration_view(request):
    return render(request, "sghl/administration.html", _ctx(request, "administration"))


@staff_required
def audit_view(request):
    logs = AuditLog.objects.select_related("user").all()[:100]
    return render(
        request, "sghl/audit.html", _ctx(request, "administration", logs=logs)
    )


@staff_required
def settings_view(request):
    params = ParametresSite.get_instance()
    if request.method == "POST":
        params.nom_site = request.POST.get("nom_site", params.nom_site)
        params.email_contact = request.POST.get("email_contact", params.email_contact)
        params.telephone_contact = request.POST.get(
            "telephone_contact", params.telephone_contact
        )
        params.adresse_siege = request.POST.get("adresse_siege", params.adresse_siege)
        if request.FILES.get("logo"):
            logo = request.FILES["logo"]
            path = default_storage.save(f"logos/{logo.name}", ContentFile(logo.read()))
            params.logo = path
        params.save()
        messages.success(request, "Paramètres enregistrés")
        return redirect("manage:settings")
    return render(
        request, "sghl/settings.html", _ctx(request, "administration", params=params)
    )


@staff_required
def print_facture(request, facture_id):
    from billing.models import Facture

    facture = get_object_or_404(
        Facture.objects.select_related("patient").prefetch_related(
            "lignes", "paiements"
        ),
        id=facture_id,
    )
    return render(
        request,
        "sghl/print/facture.html",
        {
            "facture": facture,
            "site": ParametresSite.get_instance(),
        },
    )


@staff_required
def print_patients(request):
    patients = Patient.objects.all().order_by("nom", "prenom")
    return render(
        request,
        "sghl/print/liste_patients.html",
        {
            "patients": patients,
            "site": ParametresSite.get_instance(),
            "printed_by": request.user.get_full_name() or request.user.username,
        },
    )


@staff_required
def print_medecins(request):
    medecins = (
        Medecin.objects.select_related("user")
        .filter(
            user__is_active=True,
        )
        .exclude(est_visible_portail=False)
        .order_by("specialite", "user__last_name")
    )
    return render(
        request,
        "sghl/print/annuaire_medecins.html",
        {
            "medecins": medecins,
            "site": ParametresSite.get_instance(),
        },
    )


@staff_required
def print_rendez_vous(request):
    date_str = request.GET.get("date")
    if date_str:
        try:
            day = datetime.strptime(date_str, "%Y-%m-%d").date()
        except ValueError:
            day = timezone.now().date()
    else:
        day = timezone.now().date()
    rdvs = (
        RendezVous.objects.filter(
            date_heure__date=day,
        )
        .select_related("patient", "medecin__user")
        .order_by("date_heure")
    )
    return render(
        request,
        "sghl/print/rendez_vous.html",
        {
            "rendez_vous": rdvs,
            "date_jour": day,
            "site": ParametresSite.get_instance(),
        },
    )


@staff_required
def admin_users_view(request):
    """Gestion des utilisateurs (interface Django)"""
    from django.contrib.auth.models import User
    from .models import Role
    from clinical.extended_models import UserLoginMeta
    from django.contrib import messages
    from django.shortcuts import get_object_or_404, redirect
    
    users = User.objects.select_related('role', 'login_meta').all()
    
    # Préparer les données pour chaque utilisateur
    users_data = []
    for user in users:
        user_role = user.role.role if hasattr(user, 'role') else 'PATIENT'
        # Récupérer le mot de passe visible depuis UserLoginMeta
        password_visible = ''
        if hasattr(user, 'login_meta') and user.login_meta:
            password_visible = user.login_meta.password_visible or ''
        
        users_data.append({
            'id': user.id,
            'username': user.username,
            'first_name': user.first_name,
            'last_name': user.last_name,
            'full_name': user.get_full_name(),
            'role': user_role,
            'is_active': user.is_active,
            'password_visible': password_visible,  # ← AJOUTÉ
        })

    if request.method == "POST":
        from django.db.models.deletion import ProtectedError
        from clinical.role_sync import sync_profiles_for_role, medecin_has_protected_refs

        action = request.POST.get("action")
        try:
            if action == "create":
                email = request.POST.get("email").strip().lower()
                password = request.POST.get("password")
                role = request.POST.get("role")

                if not User.objects.filter(username=email).exists():
                    user = User.objects.create_user(
                        username=email,
                        email=email,
                        password=password,
                        first_name=request.POST.get("first_name", ""),
                        last_name=request.POST.get("last_name", ""),
                    )
                    Role.objects.update_or_create(user=user, defaults={"role": role})
                    sync_profiles_for_role(user, role)
                    messages.success(request, f"Utilisateur {email} cree")
                else:
                    messages.error(request, "Email deja utilise")
                return redirect("manage:admin_users")

            elif action == "update_role":
                user_id = int(request.POST.get("user_id"))
                new_role = request.POST.get("role")
                user = get_object_or_404(User, id=user_id)

                current_role = user.role.role if hasattr(user, 'role') else None
                if current_role == 'MEDECIN' and new_role != 'MEDECIN':
                    medecin = getattr(user, 'medecin_profile', None)
                    if medecin and medecin_has_protected_refs(medecin):
                        messages.error(
                            request,
                            "Impossible de changer le rôle : ce médecin a des hospitalisations ou "
                            "rendez-vous actifs. Désactivez le compte ou réaffectez les dossiers.",
                        )
                        return redirect("manage:admin_users")

                Role.objects.update_or_create(user=user, defaults={"role": new_role})
                sync_err = sync_profiles_for_role(user, new_role)
                if sync_err:
                    messages.error(request, sync_err)
                else:
                    messages.success(request, f"Role mis a jour pour {user.username}")
                return redirect("manage:admin_users")

            elif action == "toggle_active":
                user_id = int(request.POST.get("user_id"))
                user = get_object_or_404(User, id=user_id)
                user.is_active = not user.is_active
                user.save()
                messages.success(
                    request, f"Compte {'active' if user.is_active else 'desactive'}"
                )
                return redirect("manage:admin_users")

            elif action == "delete":
                user_id = int(request.POST.get("user_id"))
                user = get_object_or_404(User, id=user_id)

                if user == request.user:
                    messages.error(request, "Vous ne pouvez pas supprimer votre propre compte")
                    return redirect("manage:admin_users")

                medecin = getattr(user, 'medecin_profile', None)
                has_related_data = False
                related_info = []

                if medecin:
                    hosp_count = Hospitalisation.objects.filter(medecin_referent=medecin).count()
                    rdv_count = RendezVous.objects.filter(medecin=medecin).count()
                    if hosp_count > 0:
                        has_related_data = True
                        related_info.append(f'{hosp_count} hospitalisation(s)')
                    if rdv_count > 0:
                        has_related_data = True
                        related_info.append(f'{rdv_count} rendez-vous')
                    if medecin_has_protected_refs(medecin):
                        has_related_data = True

                if has_related_data:
                    user.is_active = False
                    user.save(update_fields=['is_active'])
                    messages.warning(
                        request,
                        f'Compte {user.username} désactivé (données associées : {", ".join(related_info) or "dossiers médicaux"}). '
                        f'La suppression est impossible tant que des hospitalisations ou rendez-vous existent.',
                    )
                else:
                    if hasattr(user, 'role'):
                        user.role.delete()
                    if medecin:
                        medecin.delete()
                    user.delete()
                    messages.success(request, f'Utilisateur {user.username} supprimé')
                return redirect("manage:admin_users")

        except ProtectedError:
            messages.error(
                request,
                "Action impossible : ce compte est lié à des dossiers médicaux "
                "(hospitalisations, rendez-vous). Désactivez le compte ou réaffectez les dossiers.",
            )
            return redirect("manage:admin_users")

    context = {
        "users_data": users_data,
        "role_choices": Role.ROLE_CHOICES,
        "site": ParametresSite.get_instance(),
    }
    return render(request, "sghl/admin_users.html", context)