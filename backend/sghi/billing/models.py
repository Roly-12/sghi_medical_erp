# backend/sghi/billing/models.py
from django.db import models
from django.core.validators import MinValueValidator
from clinical.models import Patient, Hospitalisation, Service  # noqa: F401
from django.utils import timezone

class Assurance(models.Model):
    """Modèle pour les compagnies d'assurance"""
    nom = models.CharField(max_length=200)
    code = models.CharField(max_length=50, unique=True)
    taux_reduction = models.DecimalField(max_digits=5, decimal_places=2, default=0, help_text="Pourcentage de réduction")
    contact = models.CharField(max_length=100)
    telephone = models.CharField(max_length=20)
    email = models.EmailField()
    est_actif = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    
    def __str__(self):
        return f"{self.nom} ({self.taux_reduction}%)"
    
    class Meta:
        verbose_name = "Assurance"
        verbose_name_plural = "Assurances"


class PatientAssurance(models.Model):
    """Lien entre un patient et son assurance"""
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE, related_name='assurances')
    assurance = models.ForeignKey(Assurance, on_delete=models.PROTECT)
    numero_affiliation = models.CharField(max_length=100)
    date_debut = models.DateField()
    date_fin = models.DateField(null=True, blank=True)
    est_active = models.BooleanField(default=True)
    
    def __str__(self):
        return f"{self.patient} - {self.assurance.nom}"
    
    class Meta:
        verbose_name = "Assurance patient"
        verbose_name_plural = "Assurances patients"


class Facture(models.Model):
    STATUT_CHOICES = [
        ('BROUILLON', 'Brouillon'),
        ('EN_ATTENTE', 'En attente de paiement'),
        ('PARTIELLEMENT_PAYEE', 'Partiellement payée'),
        ('PAYEE', 'Payée'),
        ('ANNULEE', 'Annulée'),
    ]
    
    numero_facture = models.CharField(max_length=50, unique=True, blank=True)
    patient = models.ForeignKey(Patient, on_delete=models.PROTECT, related_name='factures')
    hospitalisation = models.ForeignKey(Hospitalisation, on_delete=models.SET_NULL, null=True, blank=True, related_name='factures')
    date_creation = models.DateTimeField(auto_now_add=True)
    date_echeance = models.DateField()
    montant_total = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    montant_apres_reduction = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    reduction_appliquee = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    statut = models.CharField(max_length=20, choices=STATUT_CHOICES, default='BROUILLON')
    notes = models.TextField(blank=True)
    
    def save(self, *args, **kwargs):
        if not self.numero_facture:
            # Générer un numéro de facture unique
            year = timezone.now().year
            last_facture = Facture.objects.filter(numero_facture__startswith=f"FAC-{year}").order_by('-id').first()
            if last_facture:
                last_num = int(last_facture.numero_facture.split('-')[-1])
                new_num = last_num + 1
            else:
                new_num = 1
            self.numero_facture = f"FAC-{year}-{str(new_num).zfill(6)}"
        super().save(*args, **kwargs)
    
    def montant_restant(self):
        total_paye = self.paiements.aggregate(total=models.Sum('montant'))['total'] or 0
        return float(self.montant_apres_reduction) - float(total_paye)
    
    def est_soldee(self):
        return self.montant_restant() <= 0
    
    def mettre_a_jour_statut(self):
        if self.montant_restant() <= 0:
            self.statut = 'PAYEE'
        elif self.paiements.exists():
            self.statut = 'PARTIELLEMENT_PAYEE'
        else:
            self.statut = 'EN_ATTENTE'
        self.save(update_fields=['statut'])
    
    def __str__(self):
        return f"{self.numero_facture} - {self.patient} - {self.montant_apres_reduction} FCFA"
    
    class Meta:
        verbose_name = "Facture"
        verbose_name_plural = "Factures"
        ordering = ['-date_creation']


class LigneFacture(models.Model):
    TYPE_CHOICES = [
        ('CONSULTATION', 'Consultation'),
        ('HOSPITALISATION', 'Hospitalisation'),
        ('EXAMEN_LABO', 'Examen laboratoire'),
        ('MEDICAMENT', 'Médicament'),
        ('CONSOMMABLE', 'Consommable'),
        ('ACTE', 'Acte médical'),
    ]
    
    facture = models.ForeignKey(Facture, on_delete=models.CASCADE, related_name='lignes')
    type_ligne = models.CharField(max_length=20, choices=TYPE_CHOICES)
    description = models.CharField(max_length=255)
    reference_id = models.IntegerField(null=True, blank=True, help_text="ID de l'objet lié (examen, medicament, etc.)")
    quantite = models.IntegerField(default=1, validators=[MinValueValidator(1)])
    prix_unitaire = models.DecimalField(max_digits=10, decimal_places=2)
    total = models.DecimalField(max_digits=10, decimal_places=2, blank=True)
    
    def save(self, *args, **kwargs):
        self.total = self.quantite * self.prix_unitaire
        super().save(*args, **kwargs)
        # Mettre à jour le total de la facture
        total_facture = self.facture.lignes.aggregate(total=models.Sum('total'))['total'] or 0
        self.facture.montant_total = total_facture
        self.facture.montant_apres_reduction = total_facture - self.facture.reduction_appliquee
        self.facture.save(update_fields=['montant_total', 'montant_apres_reduction'])
    
    def __str__(self):
        return f"{self.description} - {self.total} FCFA"
    
    class Meta:
        verbose_name = "Ligne de facture"
        verbose_name_plural = "Lignes de facture"


class Paiement(models.Model):
    MODE_CHOICES = [
        ('ESPECES', 'Espèces'),
        ('CARTE', 'Carte bancaire'),
        ('VIREMENT', 'Virement bancaire'),
        ('MTN', 'MTN Mobile Money'),
        ('AIRTEL', 'Airtel Money'),
        ('ORANGE', 'Orange Money'),
    ]
    
    facture = models.ForeignKey(Facture, on_delete=models.CASCADE, related_name='paiements')
    montant = models.DecimalField(max_digits=12, decimal_places=2, validators=[MinValueValidator(0.01)])
    mode_paiement = models.CharField(max_length=20, choices=MODE_CHOICES)
    reference = models.CharField(max_length=100, blank=True, help_text="Référence transaction mobile money")
    date_paiement = models.DateTimeField(auto_now_add=True)
    est_valide = models.BooleanField(default=True)
    
    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)
        self.facture.mettre_a_jour_statut()
    
    def __str__(self):
        return f"Paiement {self.mode_paiement} - {self.montant} FCFA - {self.facture.numero_facture}"
    
    class Meta:
        verbose_name = "Paiement"
        verbose_name_plural = "Paiements"
        ordering = ['-date_paiement']


class JournalComptable(models.Model):
    """Journal comptable immuable — conformité financière CdC."""
    TYPE_CHOICES = [('DEBIT', 'Débit'), ('CREDIT', 'Crédit')]
    reference = models.CharField(max_length=50, unique=True)
    date_ecriture = models.DateTimeField(auto_now_add=True)
    type_ecriture = models.CharField(max_length=10, choices=TYPE_CHOICES)
    compte = models.CharField(max_length=20, default='411000')
    libelle = models.CharField(max_length=255)
    montant = models.DecimalField(max_digits=12, decimal_places=2)
    facture = models.ForeignKey(Facture, on_delete=models.PROTECT, null=True, blank=True, related_name='ecritures')
    utilisateur = models.ForeignKey('auth.User', on_delete=models.SET_NULL, null=True)
    hash_integrite = models.CharField(max_length=64, blank=True)

    class Meta:
        ordering = ['-date_ecriture']
        verbose_name = 'Écriture comptable'

    def save(self, *args, **kwargs):
        if self.pk:
            raise ValueError('Écriture comptable immuable')
        import hashlib
        if not self.hash_integrite:
            raw = f"{self.reference}{self.type_ecriture}{self.montant}{self.libelle}"
            self.hash_integrite = hashlib.sha256(raw.encode()).hexdigest()
        super().save(*args, **kwargs)