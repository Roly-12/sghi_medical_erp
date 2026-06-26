"""Modèles métier SGHL — extensions cahier des charges."""
from django.db import models
from django.contrib.auth.models import User


class CodeCIM10(models.Model):
    code = models.CharField(max_length=10, unique=True, db_index=True)
    libelle = models.CharField(max_length=500)
    chapitre = models.CharField(max_length=200, blank=True)

    class Meta:
        ordering = ['code']
        verbose_name = 'Code CIM-10'

    def __str__(self):
        return f"{self.code} — {self.libelle[:60]}"


class Consultation(models.Model):
    STATUTS = [('OUVERTE', 'Ouverte'), ('CLOTUREE', 'Clôturée'), ('ANNULEE', 'Annulée')]
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='consultations')
    medecin = models.ForeignKey('Medecin', on_delete=models.PROTECT, related_name='consultations')
    hospitalisation = models.ForeignKey(
        'Hospitalisation', on_delete=models.SET_NULL, null=True, blank=True, related_name='consultations'
    )
    code_cim10 = models.ForeignKey(CodeCIM10, on_delete=models.SET_NULL, null=True, blank=True)
    diagnostic_libre = models.TextField(blank=True)
    motif = models.TextField(default='Consultation')
    notes_cliniques = models.TextField(blank=True)
    statut = models.CharField(max_length=20, choices=STATUTS, default='OUVERTE')
    date_consultation = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-date_consultation']


class DocumentMedical(models.Model):
    TYPES = [
        ('ORDONNANCE', 'Ordonnance'), ('IMAGERIE', 'Imagerie'), ('LABO', 'Résultat labo'),
        ('AUTRE', 'Autre'),
    ]
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='documents')
    consultation = models.ForeignKey(Consultation, on_delete=models.SET_NULL, null=True, blank=True)
    type_document = models.CharField(max_length=20, choices=TYPES, default='AUTRE')
    titre = models.CharField(max_length=200)
    fichier = models.FileField(upload_to='documents_medicaux/%Y/%m/')
    mime_type = models.CharField(max_length=100, blank=True)
    taille_octets = models.PositiveIntegerField(default=0)
    uploade_par = models.ForeignKey(User, on_delete=models.SET_NULL, null=True)
    est_chiffre = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


class TransfertHospitalisation(models.Model):
    hospitalisation = models.ForeignKey('Hospitalisation', on_delete=models.CASCADE, related_name='transferts')
    lit_source = models.ForeignKey('Lit', on_delete=models.PROTECT, related_name='transferts_sortants')
    lit_destination = models.ForeignKey('Lit', on_delete=models.PROTECT, related_name='transferts_entrants')
    service_destination = models.ForeignKey('Service', on_delete=models.PROTECT)
    motif = models.TextField()
    effectue_par = models.ForeignKey(User, on_delete=models.SET_NULL, null=True)
    date_transfert = models.DateTimeField(auto_now_add=True)


class ConstanteVitale(models.Model):
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='constantes')
    hospitalisation = models.ForeignKey(
        'Hospitalisation', on_delete=models.SET_NULL, null=True, blank=True, related_name='constantes'
    )
    infirmier = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, related_name='constantes_saisies')
    tension_systolique = models.PositiveSmallIntegerField(null=True, blank=True)
    tension_diastolique = models.PositiveSmallIntegerField(null=True, blank=True)
    frequence_cardiaque = models.PositiveSmallIntegerField(null=True, blank=True)
    frequence_respiratoire = models.PositiveSmallIntegerField(null=True, blank=True)
    temperature = models.DecimalField(max_digits=4, decimal_places=1, null=True, blank=True)
    spo2 = models.PositiveSmallIntegerField(null=True, blank=True)
    glycemie = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True)
    poids = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True)
    notes = models.TextField(blank=True)
    date_mesure = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-date_mesure']


class PlanSoin(models.Model):
    STATUTS = [('ACTIF', 'Actif'), ('TERMINE', 'Terminé'), ('ANNULE', 'Annulé')]
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='plans_soin')
    hospitalisation = models.ForeignKey('Hospitalisation', on_delete=models.CASCADE, related_name='plans_soin')
    prescription = models.ForeignKey('Prescription', on_delete=models.SET_NULL, null=True, blank=True)
    libelle = models.CharField(max_length=255)
    frequence_heures = models.PositiveIntegerField(default=8)
    prochaine_dose = models.DateTimeField(null=True, blank=True)
    statut = models.CharField(max_length=20, choices=STATUTS, default='ACTIF')
    created_at = models.DateTimeField(auto_now_add=True)


class AdministrationSoin(models.Model):
    STATUTS = [('PREVU', 'Prévu'), ('FAIT', 'Administré'), ('OMIS', 'Omis')]
    plan_soin = models.ForeignKey(PlanSoin, on_delete=models.CASCADE, related_name='administrations')
    infirmier = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True)
    date_prevue = models.DateTimeField()
    date_reelle = models.DateTimeField(null=True, blank=True)
    statut = models.CharField(max_length=10, choices=STATUTS, default='PREVU')
    commentaire = models.TextField(blank=True)


class ConsentementPatient(models.Model):
    TYPES = [
        ('SOINS', 'Consentement aux soins'), ('DONNEES', 'Traitement des données'),
        ('PARTAGE', 'Partage dossier médical'),
    ]
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='consentements')
    type_consentement = models.CharField(max_length=20, choices=TYPES)
    accepte = models.BooleanField(default=False)
    date_consentement = models.DateTimeField(auto_now_add=True)
    ip_address = models.CharField(max_length=50, blank=True)


class DisponibiliteMedecin(models.Model):
    JOURS = [(i, d) for i, d in enumerate(
        ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche']
    )]
    medecin = models.ForeignKey('Medecin', on_delete=models.CASCADE, related_name='disponibilites')
    jour_semaine = models.PositiveSmallIntegerField(choices=JOURS)
    heure_debut = models.TimeField()
    heure_fin = models.TimeField()
    duree_rdv_minutes = models.PositiveSmallIntegerField(default=30)


class PushDeviceToken(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='push_tokens')
    token = models.CharField(max_length=512, unique=True)
    platform = models.CharField(max_length=20, default='android')
    actif = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)


class ConversationMedicale(models.Model):
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='conversations')
    medecin = models.ForeignKey('Medecin', on_delete=models.SET_NULL, null=True, blank=True)
    sujet = models.CharField(max_length=200, default='Consultation')
    est_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)


class MessageMedical(models.Model):
    conversation = models.ForeignKey(ConversationMedicale, on_delete=models.CASCADE, related_name='messages')
    auteur = models.ForeignKey(User, on_delete=models.CASCADE)
    contenu = models.TextField()
    lu = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at']


class RappelMedicament(models.Model):
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='rappels_medicaments')
    prescription = models.ForeignKey('Prescription', on_delete=models.CASCADE, null=True, blank=True)
    libelle = models.CharField(max_length=200)
    heure_rappel = models.TimeField()
    actif = models.BooleanField(default=True)


class SuiviPostOperatoire(models.Model):
    """Suivi post-opératoire saisi par le patient (mobile / portail)."""
    patient = models.ForeignKey('Patient', on_delete=models.CASCADE, related_name='suivis_post_op')
    hospitalisation = models.ForeignKey(
        'Hospitalisation', on_delete=models.SET_NULL, null=True, blank=True, related_name='suivis_post_op'
    )
    jour_post_op = models.PositiveSmallIntegerField(default=1)
    douleur = models.PositiveSmallIntegerField(default=0, help_text='Échelle 0-10')
    temperature = models.DecimalField(max_digits=4, decimal_places=1, null=True, blank=True)
    symptomes = models.TextField(blank=True)
    notes = models.TextField(blank=True)
    alerte_medecin = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


class UserLoginMeta(models.Model):
    """Métadonnées admin : mot de passe affichable + popup à la prochaine connexion staff."""
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='login_meta')
    password_visible = models.CharField(max_length=128, blank=True)
    show_credentials_popup = models.BooleanField(default=False)
    popup_message = models.TextField(blank=True)
    updated_at = models.DateTimeField(auto_now=True)


class PasswordResetRequest(models.Model):
    KIND_CHOICES = [('patient', 'Patient'), ('staff', 'Personnel')]
    STATUS_CHOICES = [
        ('pending', 'En attente'),
        ('done', 'Traité'),
        ('rejected', 'Refusé'),
    ]
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='password_reset_requests')
    kind = models.CharField(max_length=10, choices=KIND_CHOICES)
    status = models.CharField(max_length=12, choices=STATUS_CHOICES, default='pending')
    message = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    processed_at = models.DateTimeField(null=True, blank=True)
    processed_by = models.ForeignKey(
        User, on_delete=models.SET_NULL, null=True, blank=True, related_name='processed_password_requests',
    )
    new_password_hint = models.CharField(max_length=128, blank=True)

    class Meta:
        ordering = ['-created_at']


class PatientPasswordResetToken(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE)
    token = models.CharField(max_length=64, unique=True)
    expires_at = models.DateTimeField()
    used = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)
