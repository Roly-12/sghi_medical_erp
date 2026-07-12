# backend/sghi/utils/exporters.py
import csv
from io import StringIO
from django.http import HttpResponse
from django.db.models import QuerySet
from datetime import datetime

from sghi.document_branding import get_site_branding, branded_csv_response


class CSVExporter:
    """Exporteur CSV générique avec en-tête branding site."""

    @staticmethod
    def export(queryset: QuerySet, fields: list, filename: str = None, title: str = "Export") -> HttpResponse:
        if not filename:
            filename = f"export_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv"

        headers = [field.replace("_", " ").replace("__", " — ").title() for field in fields]
        rows = []
        for obj in queryset:
            row = []
            for field in fields:
                parts = field.split("__")
                value = obj
                for part in parts:
                    value = getattr(value, part, None)
                    if value is None:
                        break
                if callable(value):
                    value = value()
                row.append(str(value) if value is not None else "")
            rows.append(row)
        return branded_csv_response(filename, headers, rows, title=title)


class HospitalisationExporter(CSVExporter):
    @staticmethod
    def export_hospitalisations(queryset):
        fields = [
            "id", "patient__nom", "patient__prenom", "patient__telephone",
            "lit__numero", "lit__chambre__service__nom", "medecin_referent__user__last_name",
            "date_entree", "date_sortie", "motif", "statut",
        ]
        return CSVExporter.export(queryset, fields, "hospitalisations.csv", "Export hospitalisations")


class PharmacyExporter(CSVExporter):
    @staticmethod
    def export_produits(queryset):
        fields = [
            "code", "nom", "categorie", "unite", "quantite_stock", "seuil_alerte",
            "prix_achat", "prix_vente", "lot", "date_fabrication", "date_peremption", "fournisseur__nom",
        ]
        return CSVExporter.export(queryset, fields, "pharmacy_stock.csv", "Inventaire pharmacie")

    @staticmethod
    def export_mouvements(queryset):
        fields = [
            "produit__nom", "type_mouvement", "quantite", "quantite_avant", "quantite_apres",
            "motif", "reference", "utilisateur__username", "created_at",
        ]
        return CSVExporter.export(queryset, fields, "pharmacy_movements.csv", "Mouvements pharmacie")


class LaboratoryExporter(CSVExporter):
    @staticmethod
    def export_examens(queryset):
        fields = [
            "patient__nom", "patient__prenom", "type_examen__nom", "medecin__user__last_name",
            "date_prescription", "date_prelevement", "date_resultat", "statut",
        ]
        return CSVExporter.export(queryset, fields, "laboratory_exams.csv", "Examens laboratoire")


class BillingExporter(CSVExporter):
    @staticmethod
    def export_factures(queryset):
        fields = [
            "numero_facture", "patient__nom", "patient__prenom", "montant_total",
            "montant_apres_reduction", "reduction_appliquee", "statut", "date_creation", "date_echeance",
        ]
        return CSVExporter.export(queryset, fields, "billing_invoices.csv", "Factures")

    @staticmethod
    def export_paiements(queryset):
        fields = [
            "id", "facture__numero_facture", "facture__patient__nom", "facture__patient__prenom",
            "montant", "mode_paiement", "reference", "date_paiement", "est_valide",
        ]
        return CSVExporter.export(queryset, fields, "billing_payments.csv", "Paiements")
