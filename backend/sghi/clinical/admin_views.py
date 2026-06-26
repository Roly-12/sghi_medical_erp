from django.shortcuts import render, redirect, get_object_or_404
from django.contrib.auth.decorators import login_required
from django.contrib.auth import authenticate, login, logout
from django.contrib.auth.models import User
from django.contrib import messages
from django.db.models import Count, Q
from django.core.files.storage import default_storage
from django.core.files.base import ContentFile
from datetime import datetime, timedelta
import base64

# Modèles
from .models import ParametresSite, Patient, Medecin, Lit, Hospitalisation, Batiment, Service, Chambre
from pharmacy.models import ProduitPharmaceutique, MouvementStock, Fournisseur

# Sécurité
from sghi.security import generer_code_mfa, envoyer_code_mfa, verifier_code_mfa

# ========== REDIRECTIONS ==========
def home_redirect(request):
    if request.user.is_authenticated:
        return redirect('dashboard')
    return redirect('login')

# ========== AUTHENTIFICATION ==========
# Stockage temporaire des emails en attente de MFA
pending_mfa = {}

def login_view(request):
    if request.method == 'POST':
        username = request.POST.get('username')
        password = request.POST.get('password')
        user = authenticate(request, username=username, password=password)
        
        if user:
            code = generer_code_mfa()
            email = user.email
            if email and envoyer_code_mfa(email, code):
                pending_mfa[email] = user
                request.session['mfa_email'] = email
                return redirect('verify_mfa')
            else:
                login(request, user)
                return redirect('dashboard')
        else:
            return render(request, 'admin/login.html', {'error': 'Identifiants invalides'})
    return render(request, 'admin/login.html')

def verify_mfa_view(request):
    email = request.session.get('mfa_email')
    if not email:
        return redirect('login')
    
    if request.method == 'POST':
        code = request.POST.get('code')
        
        if verifier_code_mfa(email, code):
            user = pending_mfa.get(email)
            if user:
                login(request, user)
                if email in pending_mfa:
                    del pending_mfa[email]
                if 'mfa_email' in request.session:
                    del request.session['mfa_email']
                return redirect('dashboard')
        else:
            messages.error(request, 'Code invalide ou expiré')
    
    return render(request, 'admin/verify_mfa.html')

def resend_mfa_code(request):
    email = request.session.get('mfa_email')
    if email:
        code = generer_code_mfa()
        if envoyer_code_mfa(email, code):
            messages.success(request, 'Un nouveau code a été envoyé')
        else:
            messages.error(request, "Impossible d'envoyer le code")
    return redirect('verify_mfa')

def logout_view(request):
    logout(request)
    return redirect('login')

# ========== DASHBOARD ==========
@login_required
def dashboard(request):
    total_lits = Lit.objects.count()
    lits_occupes = Lit.objects.filter(occupe=True).count()
    taux_occupation = int((lits_occupes / total_lits * 100)) if total_lits > 0 else 0
    
    produits_faibles_count = 0
    try:
        produits_critiques = ProduitPharmaceutique.objects.filter(est_actif=True)
        produits_faibles_count = len([p for p in produits_critiques if p.est_critique()])
    except Exception:
        pass
    
    alertes = []
    if produits_faibles_count > 0:
        alertes.append({
            'type': 'error',
            'icon': 'medication',
            'title': 'Stock pharmacie critique',
            'message': f'{produits_faibles_count} produit(s) en dessous du seuil'
        })
    if taux_occupation > 90:
        alertes.append({
            'type': 'warning',
            'icon': 'bed',
            'title': 'Taux d\'occupation critique',
            'message': f'{taux_occupation}% des lits sont occupés'
        })
    
    context = {
        'total_patients': Patient.objects.count(),
        'total_medecins': Medecin.objects.count(),
        'total_lits': total_lits,
        'lits_occupes': lits_occupes,
        'taux_occupation': taux_occupation,
        'hospitalisations_actives': Hospitalisation.objects.filter(statut='ACTIVE').count(),
        'produits_faibles': produits_faibles_count,
        'alertes': alertes,
        'recent_patients': Hospitalisation.objects.filter(statut='ACTIVE').select_related('patient', 'lit__chambre__service')[:5],
    }
    return render(request, 'admin/dashboard.html', context)

# ========== PATIENTS ==========
@login_required
def patient_list(request):
    patients = Patient.objects.all().order_by('-created_at')
    return render(request, 'admin/patients.html', {'patients': patients})

# ========== MÉDECINS ==========
@login_required
def medecin_list(request):
    medecins = Medecin.objects.select_related('user').all()
    return render(request, 'admin/medecins.html', {'medecins': medecins})

# ========== LITS ==========
@login_required
def lit_list(request):
    lits = Lit.objects.select_related('chambre__service__batiment').all()
    return render(request, 'admin/lits.html', {'lits': lits})

# ========== HOSPITALISATIONS ==========
@login_required
def hospitalisation_list(request):
    hospitalisations = Hospitalisation.objects.select_related('patient', 'lit', 'medecin_referent').all()
    return render(request, 'admin/hospitalisations.html', {'hospitalisations': hospitalisations})

# ========== PARAMÈTRES SITE ==========
@login_required
def parametres_site(request):
    params = ParametresSite.get_instance()
    
    if request.method == 'POST':
        params.nom_site = request.POST.get('nom_site', params.nom_site)
        params.email_contact = request.POST.get('email_contact', params.email_contact)
        params.telephone_contact = request.POST.get('telephone_contact', params.telephone_contact)
        params.adresse_siege = request.POST.get('adresse_siege', params.adresse_siege)
        params.footer_texte = request.POST.get('footer_texte', params.footer_texte)
        params.couleur_primaire = request.POST.get('couleur_primaire', params.couleur_primaire)
        
        if request.FILES.get('logo'):
            logo = request.FILES['logo']
            path = default_storage.save(f'logos/{logo.name}', ContentFile(logo.read()))
            params.logo = path
            with default_storage.open(path, 'rb') as f:
                logo_base64 = base64.b64encode(f.read()).decode('utf-8')
                params.logo_base64 = f"data:image/{logo.name.split('.')[-1]};base64,{logo_base64}"
        
        params.save()
        messages.success(request, 'Paramètres mis à jour avec succès')
        return redirect('parametres')
    
    context = {'params': params}
    return render(request, 'admin/parametres.html', context)

# ========== PHARMACIE ==========
@login_required
def pharmacie_inventaire(request):
    produits = ProduitPharmaceutique.objects.filter(est_actif=True)
    produits_critiques = [p for p in produits if p.est_critique()]
    produits_perimes = [p for p in produits if p.est_perime()]
    
    stats = {
        'total_produits': produits.count(),
        'produits_critiques': len(produits_critiques),
        'produits_perimes': len(produits_perimes),
        'valeur_stock': sum(p.valeur_stock() for p in produits),
    }
    
    context = {
        'produits': produits,
        'produits_critiques': produits_critiques,
        'stats': stats,
        'active_tab': 'inventaire'
    }
    return render(request, 'admin/pharmacie/inventaire.html', context)

@login_required
def pharmacie_mouvement(request, produit_id=None):
    produit = None
    if produit_id:
        produit = get_object_or_404(ProduitPharmaceutique, id=produit_id)
    
    if request.method == 'POST':
        produit_id = request.POST.get('produit_id')
        type_mouvement = request.POST.get('type_mouvement')
        quantite = int(request.POST.get('quantite'))
        motif = request.POST.get('motif')
        reference = request.POST.get('reference', '')
        
        produit = get_object_or_404(ProduitPharmaceutique, id=produit_id)
        
        if type_mouvement == 'SORTIE' and produit.quantite_stock < quantite:
            messages.error(request, f"Stock insuffisant. Disponible: {produit.quantite_stock}")
        else:
            MouvementStock.objects.create(
                produit=produit,
                type_mouvement=type_mouvement,
                quantite=quantite,
                motif=motif,
                reference=reference,
                utilisateur=request.user
            )
            messages.success(request, f"Mouvement enregistré. Nouveau stock: {produit.quantite_stock}")
            return redirect('pharmacie_inventaire')
    
    produits_list = ProduitPharmaceutique.objects.filter(est_actif=True)
    context = {
        'produit_selected': produit,
        'produits': produits_list,
        'active_tab': 'mouvement'
    }
    return render(request, 'admin/pharmacie/mouvement.html', context)

@login_required
def pharmacie_fournisseurs(request):
    fournisseurs = Fournisseur.objects.all()
    
    if request.method == 'POST':
        Fournisseur.objects.create(
            nom=request.POST.get('nom'),
            code=request.POST.get('code'),
            contact_personne=request.POST.get('contact_personne'),
            telephone=request.POST.get('telephone'),
            email=request.POST.get('email'),
            adresse=request.POST.get('adresse')
        )
        messages.success(request, "Fournisseur ajouté")
        return redirect('pharmacie_fournisseurs')
    
    context = {
        'fournisseurs': fournisseurs,
        'active_tab': 'fournisseurs'
    }
    return render(request, 'admin/pharmacie/fournisseurs.html', context)

@login_required
def pharmacie_historique(request):
    mouvements = MouvementStock.objects.select_related('produit', 'utilisateur').all()[:100]
    context = {
        'mouvements': mouvements,
        'active_tab': 'historique'
    }
    return render(request, 'admin/pharmacie/historique.html', context)