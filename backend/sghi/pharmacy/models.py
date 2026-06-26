from django.db import models
from django.contrib.auth.models import User
from datetime import date

class Fournisseur(models.Model):
    nom = models.CharField(max_length=200)
    code = models.CharField(max_length=50, unique=True)
    contact_personne = models.CharField(max_length=100)
    telephone = models.CharField(max_length=20)
    email = models.EmailField()
    adresse = models.TextField()
    est_actif = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    
    def __str__(self):
        return self.nom
    
    class Meta:
        verbose_name = "Fournisseur"
        verbose_name_plural = "Fournisseurs"

class ProduitPharmaceutique(models.Model):
    CATEGORIE_CHOICES = [
        ('MEDICAMENT', 'Médicament'),
        ('CONSOMMABLE', 'Consommable médical'),
        ('MATERIEL', 'Matériel'),
        ('REACTIF', 'Réactif laboratoire'),
    ]
    
    UNITE_CHOICES = [
        ('comprime', 'Comprimé'),
        ('gelule', 'Gélule'),
        ('ampoule', 'Ampoule'),
        ('ml', 'Millilitre'),
        ('mg', 'Milligramme'),
        ('unite', 'Unité'),
        ('boite', 'Boîte'),
    ]
    
    code = models.CharField(max_length=50, unique=True)
    code_barres = models.CharField(max_length=100, blank=True)
    nom = models.CharField(max_length=200)
    categorie = models.CharField(max_length=20, choices=CATEGORIE_CHOICES, default='MEDICAMENT')
    description = models.TextField(blank=True)
    unite = models.CharField(max_length=20, choices=UNITE_CHOICES, default='unite')
    
    # Stock
    quantite_stock = models.IntegerField(default=0)
    seuil_alerte = models.IntegerField(default=10)
    emplacement = models.CharField(max_length=100, blank=True, help_text="Localisation dans la pharmacie")
    
    # Prix
    prix_achat = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    prix_vente = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    
    # Lot et péremption
    lot = models.CharField(max_length=50)
    date_fabrication = models.DateField()
    date_peremption = models.DateField()
    fournisseur = models.ForeignKey(Fournisseur, on_delete=models.SET_NULL, null=True, blank=True)
    
    # Statut
    est_actif = models.BooleanField(default=True)
    necessite_ordonnance = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    
    def __str__(self):
        return f"{self.nom} - {self.quantite_stock} {self.unite}"
    
    def est_critique(self):
        return self.quantite_stock <= self.seuil_alerte
    
    def est_perime(self):
        return self.date_peremption < date.today()
    
    def valeur_stock(self):
        return self.quantite_stock * self.prix_achat
    
    class Meta:
        verbose_name = "Produit pharmaceutique"
        verbose_name_plural = "Produits pharmaceutiques"

class MouvementStock(models.Model):
    TYPE_CHOICES = [
        ('ENTREE', 'Entrée (Achat)'),
        ('SORTIE', 'Sortie (Consommation)'),
        ('RETOUR', 'Retour fournisseur'),
        ('PERTE', 'Perte / Cassé'),
        ('AJUSTEMENT', 'Ajustement inventaire'),
    ]
    
    produit = models.ForeignKey(ProduitPharmaceutique, on_delete=models.CASCADE, related_name='mouvements')
    type_mouvement = models.CharField(max_length=20, choices=TYPE_CHOICES)
    quantite = models.IntegerField()
    quantite_avant = models.IntegerField()
    quantite_apres = models.IntegerField()
    motif = models.TextField()
    reference = models.CharField(max_length=100, blank=True, help_text="N° facture, N° prescription, etc.")
    prescription_liee = models.ForeignKey('clinical.Prescription', on_delete=models.SET_NULL, null=True, blank=True)
    utilisateur = models.ForeignKey(User, on_delete=models.PROTECT)
    created_at = models.DateTimeField(auto_now_add=True)
    
    def save(self, *args, **kwargs):
        # Enregistrer la quantité avant
        if not self.pk:
            self.quantite_avant = self.produit.quantite_stock
            if self.type_mouvement == 'ENTREE':
                self.quantite_apres = self.produit.quantite_stock + self.quantite
                self.produit.quantite_stock += self.quantite
            else:
                self.quantite_apres = self.produit.quantite_stock - self.quantite
                self.produit.quantite_stock -= self.quantite
            self.produit.save()
        super().save(*args, **kwargs)
    
    def __str__(self):
        return f"{self.type_mouvement} - {self.produit.nom} x{self.quantite}"
    
    class Meta:
        verbose_name = "Mouvement de stock"
        verbose_name_plural = "Mouvements de stock"
        ordering = ['-created_at']

class CommandePharmacie(models.Model):
    STATUT_CHOICES = [
        ('BROUILLON', 'Brouillon'),
        ('ENVOYEE', 'Envoyée au fournisseur'),
        ('PARTIELLE', 'Livraison partielle'),
        ('LIVREE', 'Livrée complète'),
        ('ANNULEE', 'Annulée'),
    ]
    
    numero_commande = models.CharField(max_length=50, unique=True)
    fournisseur = models.ForeignKey(Fournisseur, on_delete=models.PROTECT)
    date_commande = models.DateTimeField(auto_now_add=True)
    date_livraison_prevue = models.DateField()
    date_livraison_reelle = models.DateField(null=True, blank=True)
    statut = models.CharField(max_length=20, choices=STATUT_CHOICES, default='BROUILLON')
    montant_total = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    utilisateur = models.ForeignKey(User, on_delete=models.PROTECT)
    notes = models.TextField(blank=True)
    
    def __str__(self):
        return f"{self.numero_commande} - {self.fournisseur.nom}"
    
    def calculer_total(self):
        total = sum(ligne.total_ligne for ligne in self.lignes.all())
        self.montant_total = total
        self.save()
        return total
    
    class Meta:
        verbose_name = "Commande pharmacie"
        verbose_name_plural = "Commandes pharmacie"
        ordering = ['-date_commande']

class LigneCommande(models.Model):
    commande = models.ForeignKey(CommandePharmacie, on_delete=models.CASCADE, related_name='lignes')
    produit = models.ForeignKey(ProduitPharmaceutique, on_delete=models.PROTECT)
    quantite = models.IntegerField()
    prix_unitaire = models.DecimalField(max_digits=10, decimal_places=2)
    
    @property
    def total_ligne(self):
        return self.quantite * self.prix_unitaire
    
    def __str__(self):
        return f"{self.produit.nom} x{self.quantite}"