from django.contrib.auth.models import User
from django.db import models

from clinical.models import Service


class Personnel(models.Model):
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='personnel')
    service = models.ForeignKey(Service, on_delete=models.SET_NULL, null=True, blank=True)
    poste = models.CharField(max_length=100)
    telephone = models.CharField(max_length=20, blank=True)
    est_chef_equipe = models.BooleanField(default=False)
    est_actif = models.BooleanField(default=True)
    date_embauche = models.DateField(null=True, blank=True)

    class Meta:
        verbose_name_plural = 'Personnel'

    def __str__(self):
        return f"{self.user.get_full_name() or self.user.username} - {self.poste}"


class PlanningGarde(models.Model):
    personnel = models.ForeignKey(Personnel, on_delete=models.CASCADE, related_name='gardes')
    service = models.ForeignKey(Service, on_delete=models.CASCADE)
    date_debut = models.DateTimeField()
    date_fin = models.DateTimeField()
    notes = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['date_debut']

    def __str__(self):
        return f"Garde {self.personnel} ({self.date_debut:%d/%m/%Y})"
