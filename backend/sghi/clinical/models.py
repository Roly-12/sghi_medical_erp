from datetime import datetime

from django.db import models, transaction
from django.contrib.auth.models import User
from uuid import uuid4
from sghi.crypto import encrypt_id, decrypt_id

class Patient(models.Model):
    uuid = models.UUIDField(unique=True, db_index=True, default=uuid4)
    user = models.OneToOneField(
        User, on_delete=models.SET_NULL, null=True, blank=True, related_name='patient_profile'
    )
    nom = models.CharField(max_length=100)
    prenom = models.CharField(max_length=100)
    date_naissance = models.DateField(null=True, blank=True)
    telephone = models.CharField(max_length=20)
    email = models.EmailField(null=True, blank=True, unique=True)
    photo = models.ImageField(upload_to='patients/photos/', null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    version = models.IntegerField(default=1)

    def __str__(self):
        return f"{self.nom} {self.prenom}"

    def get_encrypted_id(self):
        return encrypt_id(self.id)
    
    @classmethod
    def get_by_encrypted_id(cls, encrypted_id):
        return cls.objects.get(id=decrypt_id(encrypted_id))

class MobileMoneyAccount(models.Model):
    patient = models.OneToOneField(Patient, on_delete=models.CASCADE, related_name='mobile_money_account')
    nom_du_compte = models.CharField(max_length=100, help_text="Nom du titulaire du compte Mobile Money")
    numero_paiement = models.CharField(max_length=20, help_text="Numéro de téléphone associé au compte Mobile Money")
    code_confirmation = models.CharField(
        max_length=128,
        help_text="Empreinte du code de confirmation (4 chiffres, stocké de façon sécurisée)",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.nom_du_compte} ({self.numero_paiement}) - {self.patient.nom}"

class Medecin(models.Model):
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='medecin_profile')
    specialite = models.CharField(max_length=100)
    telephone = models.CharField(max_length=20)
    email = models.EmailField()
    photo = models.ImageField(upload_to='medecins/photos/', null=True, blank=True)
    numero_ordre = models.CharField(max_length=50, blank=True, verbose_name="N° ordre professionnel")
    est_visible_portail = models.BooleanField(
        default=True,
        help_text="Par défaut visible web + mobile ; décocher uniquement pour masquer de l'annuaire.",
    )
    est_actif = models.BooleanField(default=True)

    def save(self, *args, **kwargs):
        if not self.pk:
            self.est_visible_portail = True
        super().save(*args, **kwargs)

    def __str__(self):
        return f"Dr {self.user.last_name} {self.user.first_name}"

# Nouvelle hiérarchie pour les lits
class Batiment(models.Model):
    nom = models.CharField(max_length=100)
    adresse = models.TextField(blank=True)
    
    def __str__(self):
        return self.nom

class Service(models.Model):
    nom = models.CharField(max_length=100)
    batiment = models.ForeignKey(Batiment, on_delete=models.CASCADE, related_name='services')
    
    def __str__(self):
        return f"{self.nom} - {self.batiment.nom}"

class Chambre(models.Model):
    numero = models.CharField(max_length=10)
    service = models.ForeignKey(Service, on_delete=models.CASCADE, related_name='chambres')
    capacite = models.IntegerField(default=1)
    
    def __str__(self):
        return f"Chambre {self.numero} - {self.service.nom}"

class Lit(models.Model):
    numero = models.CharField(max_length=10)
    chambre = models.ForeignKey(Chambre, on_delete=models.CASCADE, related_name='lits')
    occupe = models.BooleanField(default=False)
    est_actif = models.BooleanField(default=True)
    
    def __str__(self):
        return f"Lit {self.numero} - {self.chambre}"
    
    def occuper(self):
        if not self.occupe:
            self.occupe = True
            self.save()
            return True
        return False
    
    def liberer(self):
        if self.occupe:
            self.occupe = False
            self.save()
            return True
        return False

class Hospitalisation(models.Model):
    STATUTS = [
        ('EN_ATTENTE', 'En attente'),
        ('ACTIVE', 'Active'),
        ('SORTIE', 'Sorti'),
        ('TRANSFERE', 'Transféré'),
    ]
    
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE, related_name='hospitalisations')
    lit = models.ForeignKey(Lit, on_delete=models.PROTECT, related_name='hospitalisations')
    medecin_referent = models.ForeignKey(Medecin, on_delete=models.PROTECT, related_name='hospitalisations')
    date_entree = models.DateTimeField(auto_now_add=True)
    date_sortie_prevue = models.DateField(null=True, blank=True)
    date_sortie = models.DateTimeField(null=True, blank=True)
    motif = models.TextField(default='Consultation')
    statut = models.CharField(max_length=20, choices=STATUTS, default='ACTIVE')
    created_at = models.DateTimeField(auto_now_add=True)
    
    def save(self, *args, **kwargs):
        if not self.pk:  # Nouvelle hospitalisation
            if self.lit.occupe:
                raise ValueError(f"Le lit {self.lit.numero} est déjà occupé")
            self.lit.occuper()
        super().save(*args, **kwargs)
    
    def liberer_lit(self):
        self.lit.liberer()
        self.date_sortie = datetime.now()
        self.statut = 'SORTIE'
        self.save()

    @transaction.atomic
    def transferer(self, lit_destination, service_destination, motif, user=None):
        if lit_destination.occupe:
            raise ValueError(f"Lit {lit_destination.numero} occupé")
        lit_source = self.lit
        TransfertHospitalisation.objects.create(
            hospitalisation=self,
            lit_source=lit_source,
            lit_destination=lit_destination,
            service_destination=service_destination,
            motif=motif,
            effectue_par=user,
        )
        lit_source.liberer()
        self.lit = lit_destination
        lit_destination.occuper()
        self.statut = 'ACTIVE'
        self.save()
    
    def __str__(self):
        return f"{self.patient} - Lit {self.lit.numero} - {self.statut}"


class RendezVous(models.Model):
    """Prise de rendez-vous patient ↔ médecin (cahier des charges mobile/web)."""
    STATUTS = [
        ('DEMANDE', 'En attente'),
        ('CONFIRME', 'Confirmé'),
        ('ANNULE', 'Annulé'),
        ('TERMINE', 'Terminé'),
    ]
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE, related_name='rendez_vous')
    medecin = models.ForeignKey(Medecin, on_delete=models.PROTECT, related_name='rendez_vous')
    date_heure = models.DateTimeField()
    motif = models.TextField(blank=True)
    statut = models.CharField(max_length=20, choices=STATUTS, default='DEMANDE')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['date_heure']
        verbose_name_plural = 'Rendez-vous'

    def __str__(self):
        return f"RDV {self.patient} — Dr {self.medecin} ({self.date_heure})"


class CommandePatient(models.Model):
    """Commande de produits pharmacie par un patient (self-service)."""
    STATUTS = [
        ('EN_ATTENTE', 'En attente'),
        ('CONFIRME', 'Confirmée'),
        ('FACTUREE', 'Facturée'),
        ('LIVREE', 'Livrée'),
        ('ANNULE', 'Annulée'),
    ]
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE, related_name='commandes_pharmacie')
    statut = models.CharField(max_length=20, choices=STATUTS, default='EN_ATTENTE')
    notes = models.TextField(blank=True)
    motif_annulation = models.TextField(blank=True)
    facture = models.OneToOneField(
        'billing.Facture', on_delete=models.SET_NULL, null=True, blank=True, related_name='commande_pharmacie',
    )
    traite_par = models.ForeignKey(
        'auth.User', on_delete=models.SET_NULL, null=True, blank=True, related_name='commandes_pharmacie_traitees',
    )
    traite_le = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    @property
    def montant_total(self):
        return sum(l.sous_total for l in self.lignes.all())  # noqa: E741

    def __str__(self):
        return f"Commande #{self.id} — {self.patient}"


class LigneCommandePatient(models.Model):
    commande = models.ForeignKey(CommandePatient, on_delete=models.CASCADE, related_name='lignes')
    produit = models.ForeignKey('pharmacy.ProduitPharmaceutique', on_delete=models.PROTECT)
    quantite = models.PositiveIntegerField(default=1)

    @property
    def sous_total(self):
        return float(self.produit.prix_vente) * self.quantite

    def __str__(self):
        return f"{self.produit.nom} x{self.quantite}"


class Prescription(models.Model):
    STATUT_CHOICES = [
        ('BROUILLON', 'Brouillon'),
        ('VALIDEE', 'Validée'),
        ('ADMINISTREE', 'Administrée'),
        ('ANNULEE', 'Annulée'),
    ]
    
    hospitalisation = models.ForeignKey('Hospitalisation', on_delete=models.CASCADE, related_name='prescriptions')
    medecin = models.ForeignKey('Medecin', on_delete=models.PROTECT)
    date_prescription = models.DateTimeField(auto_now_add=True)
    instructions = models.TextField()
    statut = models.CharField(max_length=20, choices=STATUT_CHOICES, default='BROUILLON')
    signature_hash = models.CharField(max_length=128, blank=True)
    signee_par = models.ForeignKey(
        'Medecin', on_delete=models.SET_NULL, null=True, blank=True, related_name='prescriptions_signees'
    )
    date_signature = models.DateTimeField(null=True, blank=True)
    verrouillee = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    def signer(self, medecin, signature_hash: str):
        if self.verrouillee:
            raise ValueError('Prescription déjà verrouillée')
        self.signature_hash = signature_hash
        self.signee_par = medecin
        self.date_signature = datetime.now()
        self.verrouillee = True
        self.statut = 'VALIDEE'
        self.save()
    
    def __str__(self):
        return f"Prescription #{self.id} - {self.hospitalisation.patient}"

class LignePrescription(models.Model):
    prescription = models.ForeignKey(Prescription, on_delete=models.CASCADE, related_name='lignes')
    produit = models.ForeignKey('pharmacy.ProduitPharmaceutique', on_delete=models.PROTECT)
    quantite = models.IntegerField()
    posologie = models.CharField(max_length=200)  # Ex: "1 comprimé matin et soir"
    duree_jours = models.IntegerField()
    
    def __str__(self):
        return f"{self.produit.nom} x{self.quantite} - {self.posologie}"

class ParametresSite(models.Model):
    """Paramètres globaux du site (logo, nom, etc.)"""
    nom_site = models.CharField(max_length=100, default="SGHI Medical")
    logo = models.ImageField(upload_to='logos/', null=True, blank=True)
    logo_base64 = models.TextField(blank=True, help_text="Logo en base64 pour les rapports PDF")
    favicon = models.ImageField(upload_to='favicons/', null=True, blank=True)
    couleur_primaire = models.CharField(max_length=7, default="#003b72")
    couleur_secondaire = models.CharField(max_length=7, default="#526069")
    email_contact = models.EmailField(default="contact@sghi-medical.com")
    telephone_contact = models.CharField(max_length=20, default="+242 06 000 00 00")
    adresse_siege = models.TextField(default="Brazzaville, République du Congo")
    footer_texte = models.CharField(max_length=200, default="SGHI - Système Hospitalier Intégré")
    updated_at = models.DateTimeField(auto_now=True)
    
    class Meta:
        verbose_name_plural = "Paramètres du site"
    
    def __str__(self):
        return self.nom_site
    
    @classmethod
    def get_instance(cls):
        """Récupère l'instance unique des paramètres"""
        instance, created = cls.objects.get_or_create(id=1)
        return instance

class Role(models.Model):
    ROLE_CHOICES = [
        ('SUPER_ADMIN', 'Super Administrateur'),
        ('ADMIN', 'Administrateur'),
        ('SECRETAIRE', 'Secrétaire médicale'),
        ('MEDECIN', 'Médecin'),
        ('INFIRMIER', 'Infirmier'),
        ('PHARMACIEN', 'Pharmacien'),
        ('LABORANTIN', 'Technicien laboratoire'),
        ('BIOLOGISTE', 'Biologiste'),
        ('COMPTABLE', 'Comptable'),
        ('PATIENT', 'Patient'),
    ]
    
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='role')
    role = models.CharField(max_length=20, choices=ROLE_CHOICES, default='PATIENT')
    service = models.ForeignKey('Service', on_delete=models.SET_NULL, null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    
    def __str__(self):
        return f"{self.user.username} - {self.get_role_display()}"
    
    def has_permission(self, permission):
        # Permissions par rôle
        permissions = {
            'SUPER_ADMIN': ['all'],
            'ADMIN': ['view_dashboard', 'manage_users', 'manage_lits', 'manage_settings', 'view_all_patients'],
            'SECRETAIRE': [
                'view_dashboard', 'manage_patients', 'manage_rdv', 'manage_medecins',
                'manage_billing', 'print_documents', 'view_hospitalisations',
            ],
            'MEDECIN': ['view_patients_service', 'create_prescription', 'view_laboratory_results', 'view_hospitalisations'],
            'INFIRMIER': ['view_patients_service', 'record_soins', 'view_constantes'],
            'PHARMACIEN': ['manage_pharmacy', 'view_prescriptions'],
            'LABORANTIN': ['manage_analyses', 'enter_results'],
            'BIOLOGISTE': ['validate_results', 'manage_analyses'],
            'COMPTABLE': ['manage_billing', 'record_payments', 'view_journal'],
            'PATIENT': ['view_own_records', 'view_results'],
        }
        user_perms = permissions.get(self.role, [])
        return 'all' in user_perms or permission in user_perms


class ImmutableAuditQuerySet(models.QuerySet):
    def delete(self):
        raise ValueError("Suppression en masse interdite — journal comptable immuable")

    def update(self, **kwargs):
        raise ValueError("Modification interdite — journal comptable immuable")


class AuditLog(models.Model):
    """Journal immuable de toutes les actions utilisateur"""
    objects = ImmutableAuditQuerySet.as_manager()
    user = models.ForeignKey(
        'auth.User', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='audit_logs'
    )
    role = models.CharField(max_length=50, blank=True)
    action = models.CharField(max_length=150)
    path = models.CharField(max_length=300)
    method = models.CharField(max_length=10)
    object_type = models.CharField(max_length=150, blank=True)
    object_id = models.CharField(max_length=100, blank=True)
    message = models.TextField(blank=True)
    data = models.JSONField(default=dict, blank=True)
    ip_address = models.CharField(max_length=50, blank=True)
    user_agent = models.CharField(max_length=300, blank=True)
    status_code = models.IntegerField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        db_table = 'audit_log'

    def __str__(self):
        return f"{self.created_at} - {self.user or 'Anonymous'} - {self.action}"

    def save(self, *args, **kwargs):
        if self.pk:
            raise ValueError("Les enregistrements d'audit sont immuables")
        super().save(*args, **kwargs)

    def delete(self, *args, **kwargs):
        raise ValueError("Suppression interdite — journal comptable immuable")

from .extended_models import (  # noqa: E402
    TransfertHospitalisation,
)

class ConsultationLegacy(models.Model):
    """Consultation médicale par service"""
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE, related_name='consultations')
    medecin = models.ForeignKey(Medecin, on_delete=models.PROTECT)
    service = models.ForeignKey(Service, on_delete=models.PROTECT)
    
    # CIM-10 pour diagnostic
    code_cim10 = models.CharField(max_length=10, blank=True)
    diagnostic = models.TextField()
    prescription = models.TextField(blank=True)
    
    date_consultation = models.DateTimeField(auto_now_add=True)
    statut = models.CharField(max_length=20, default='EN_ATTENTE')
    
    def __str__(self):
        return f"Consultation {self.patient} - {self.service.nom}"

    class Meta:
        abstract = True

from .extended_models import (
    CodeCIM10,
    Consultation,
    DocumentMedical,
    TransfertHospitalisation,
    ConstanteVitale,
    PlanSoin,
    AdministrationSoin,
    ConsentementPatient,
    DisponibiliteMedecin,
    PushDeviceToken,
    ConversationMedicale,
    MessageMedical,
    RappelMedicament,
    SuiviPostOperatoire,
    UserLoginMeta,
    PasswordResetRequest,
    PatientPasswordResetToken,
)

class PhotoProfil(models.Model):
    """Photo de profil pour tous les utilisateurs (admin, staff, patients, médecins)"""
    user = models.OneToOneField('auth.User', on_delete=models.CASCADE, related_name='photo_profil')
    photo = models.ImageField(upload_to='profils/photos/%Y/%m/', null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    
    def __str__(self):
        return f"Photo de {self.user.username}"
    
    class Meta:
        verbose_name = "Photo de profil"
        verbose_name_plural = "Photos de profil"