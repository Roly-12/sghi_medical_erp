"""Modèle de statistiques par utilisateur"""
from django.db import models
from django.contrib.auth.models import User


class StatistiquesUtilisateur(models.Model):
    """Statistiques propres à chaque utilisateur"""
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='statistiques')
    
    # Statistiques consultations
    nb_consultations = models.IntegerField(default=0)
    nb_consultations_ce_mois = models.IntegerField(default=0)
    
    # Statistiques rendez-vous
    nb_rdv = models.IntegerField(default=0)
    nb_rdv_ce_mois = models.IntegerField(default=0)
    
    # Statistiques prescriptions
    nb_prescriptions = models.IntegerField(default=0)
    nb_prescriptions_ce_mois = models.IntegerField(default=0)
    
    # Statistiques hospitalisations
    nb_hospitalisations = models.IntegerField(default=0)
    nb_hospitalisations_actives = models.IntegerField(default=0)
    
    # Statistiques laboratoire
    nb_examens = models.IntegerField(default=0)
    nb_examens_ce_mois = models.IntegerField(default=0)
    
    # Statistiques facturation
    total_factures = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    total_factures_ce_mois = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    
    # Dernière activité
    derniere_activite = models.DateTimeField(auto_now=True)
    
    # Métriques personnalisées (JSON)
    metriques_personnalisees = models.JSONField(default=dict, blank=True)
    
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    
    class Meta:
        verbose_name = "Statistiques utilisateur"
        verbose_name_plural = "Statistiques utilisateurs"
    
    def __str__(self):
        return f"Statistiques {self.user.username}"
    
    def incrementer_consultations(self):
        from django.utils import timezone
        self.nb_consultations += 1
        self.nb_consultations_ce_mois += 1
        self.derniere_activite = timezone.now()
        self.save(update_fields=['nb_consultations', 'nb_consultations_ce_mois', 'derniere_activite'])
    
    def incrementer_rdv(self):
        from django.utils import timezone
        self.nb_rdv += 1
        self.nb_rdv_ce_mois += 1
        self.derniere_activite = timezone.now()
        self.save(update_fields=['nb_rdv', 'nb_rdv_ce_mois', 'derniere_activite'])
    
    def incrementer_prescriptions(self):
        from django.utils import timezone
        self.nb_prescriptions += 1
        self.nb_prescriptions_ce_mois += 1
        self.derniere_activite = timezone.now()
        self.save(update_fields=['nb_prescriptions', 'nb_prescriptions_ce_mois', 'derniere_activite'])
    
    def incrementer_examens(self):
        from django.utils import timezone
        self.nb_examens += 1
        self.nb_examens_ce_mois += 1
        self.derniere_activite = timezone.now()
        self.save(update_fields=['nb_examens', 'nb_examens_ce_mois', 'derniere_activite'])
    
    def ajouter_facture(self, montant):
        from django.utils import timezone
        from django.db.models import F
        self.total_factures = F('total_factures') + montant
        self.total_factures_ce_mois = F('total_factures_ce_mois') + montant
        self.derniere_activite = timezone.now()
        self.save(update_fields=['total_factures', 'total_factures_ce_mois', 'derniere_activite'])
    
    def reset_mensuel(self):
        """Réinitialiser les compteurs mensuels"""
        self.nb_consultations_ce_mois = 0
        self.nb_rdv_ce_mois = 0
        self.nb_prescriptions_ce_mois = 0
        self.nb_examens_ce_mois = 0
        self.total_factures_ce_mois = 0
        self.save(update_fields=[
            'nb_consultations_ce_mois', 'nb_rdv_ce_mois', 
            'nb_prescriptions_ce_mois', 'nb_examens_ce_mois', 
            'total_factures_ce_mois'
        ])
