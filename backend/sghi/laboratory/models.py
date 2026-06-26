from django.db import models
from clinical.models import Patient, Medecin, Hospitalisation

class TypeExamen(models.Model):
    nom = models.CharField(max_length=100)
    code = models.CharField(max_length=20, unique=True)
    prix = models.DecimalField(max_digits=10, decimal_places=2)
    delai_resultat_heures = models.IntegerField(default=24)
    
    def __str__(self):
        return self.nom

class Examen(models.Model):
    STATUT_CHOICES = [
        ('PRESCRIT', 'Prescrit'),
        ('EN_COURS', 'Prélèvement effectué'),
        ('AFFECTE', 'Affecté au laboratoire'),
        ('ANALYSE', 'En analyse'),
        ('VALIDE', 'Validé'),
        ('PUBLIE', 'Publié'),
    ]
    
    patient = models.ForeignKey(Patient, on_delete=models.CASCADE)
    medecin = models.ForeignKey(Medecin, on_delete=models.PROTECT)
    hospitalisation = models.ForeignKey(Hospitalisation, on_delete=models.SET_NULL, null=True, blank=True)
    type_examen = models.ForeignKey(TypeExamen, on_delete=models.PROTECT)
    date_prescription = models.DateTimeField(auto_now_add=True)
    date_prelevement = models.DateTimeField(null=True, blank=True)
    date_affectation = models.DateTimeField(null=True, blank=True)
    laborantin_affecte = models.ForeignKey(
        'auth.User', on_delete=models.SET_NULL, null=True, blank=True, related_name='examens_affectes'
    )
    date_resultat = models.DateTimeField(null=True, blank=True)

    # SLA / TAT
    tat_started_at = models.DateTimeField(null=True, blank=True)
    tat_completed_at = models.DateTimeField(null=True, blank=True)
    urgent_priority = models.IntegerField(default=0)

    statut = models.CharField(max_length=20, choices=STATUT_CHOICES, default='PRESCRIT')
    ordonnance_externe = models.BooleanField(default=False)
    qr_code = models.CharField(max_length=255, blank=True)

    
    def __str__(self):
        return f"{self.patient} - {self.type_examen.nom}"

class ResultatExamen(models.Model):
    examen = models.OneToOneField(Examen, on_delete=models.CASCADE, related_name='resultat')
    resultat = models.TextField()
    valeurs = models.JSONField(default=dict)
    commentaire = models.TextField(blank=True)
    valide_par = models.ForeignKey('clinical.Medecin', on_delete=models.SET_NULL, null=True, related_name='validations')
    biologiste_validateur = models.ForeignKey(
        'auth.User', on_delete=models.SET_NULL, null=True, blank=True, related_name='validations_biologiste'
    )

    # SLA / QC
    qc_status = models.CharField(max_length=20, default='PENDING')
    validation_deadline = models.DateTimeField(null=True, blank=True)
    qc_passed_at = models.DateTimeField(null=True, blank=True)

    date_validation = models.DateTimeField(auto_now_add=True)

    verrouille = models.BooleanField(default=False)
    fichier_pdf = models.FileField(upload_to='resultats/', null=True, blank=True)
    
    def save(self, *args, **kwargs):
        if self.pk and ResultatExamen.objects.filter(pk=self.pk, verrouille=True).exists():
            raise ValueError('Résultat validé — modification interdite')
        super().save(*args, **kwargs)
    
    def valider_biologiste(self, user):
        from django.utils import timezone
        self.verrouille = True
        self.biologiste_validateur = user
        self.qc_status = 'PASSED'
        self.qc_passed_at = timezone.now()
        self.save(update_fields=['verrouille', 'biologiste_validateur', 'qc_status', 'qc_passed_at'])

    
    def __str__(self):
        return f"Résultat {self.examen}"