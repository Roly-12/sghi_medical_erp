# backend/sghi/utils/exporters.py
import csv
from io import StringIO
from django.http import HttpResponse
from django.db.models import QuerySet
from datetime import datetime


class CSVExporter:
    """Exporteur CSV générique avec 100% ORM Django"""

    @staticmethod
    def export(queryset: QuerySet, fields: list, filename: str = None) -> HttpResponse:
        """
        Exporte un queryset Django en CSV

        Args:
            queryset: QuerySet Django (respect 100% ORM)
            fields: Liste des noms de champs à exporter
            filename: Nom du fichier (auto-généré si None)
        """
        if not filename:
            filename = f"export_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv"

        response = HttpResponse(content_type="text/csv; charset=utf-8")
        response["Content-Disposition"] = f'attachment; filename="{filename}"'

        writer = csv.writer(response, delimiter=";")

        # En-têtes
        headers = [field.replace("_", " ").title() for field in fields]
        writer.writerow(headers)

        # Données (utilisation ORM pur)
        for obj in queryset.only(*fields):
            row = []
            for field in fields:
                value = getattr(obj, field, "")
                if callable(value):
                    value = value()
                row.append(str(value) if value else "")
            writer.writerow(row)

        return response


class HospitalisationExporter(CSVExporter):
    """Export spécifique hospitalisations"""

    @staticmethod
    def export_hospitalisations(queryset):
        fields = [
            "id",
            "patient__nom",
            "patient__prenom",
            "patient__telephone",
            "lit__numero",
            "lit__chambre__service__nom",
            "medecin_referent__user__last_name",
            "date_entree",
            "date_sortie",
            "motif",
            "statut",
        ]
        return CSVExporter.export(queryset, fields, "hospitalisations.csv")


class PharmacyExporter(CSVExporter):
    """Export spécifique pharmacie"""

    @staticmethod
    def export_produits(queryset):
        fields = [
            "code",
            "nom",
            "categorie",
            "unite",
            "quantite_stock",
            "seuil_alerte",
            "prix_achat",
            "prix_vente",
            "lot",
            "date_fabrication",
            "date_peremption",
            "fournisseur__nom",
        ]
        return CSVExporter.export(queryset, fields, "pharmacy_stock.csv")

    @staticmethod
    def export_mouvements(queryset):
        fields = [
            "produit__nom",
            "type_mouvement",
            "quantite",
            "quantite_avant",
            "quantite_apres",
            "motif",
            "reference",
            "utilisateur__username",
            "created_at",
        ]
        return CSVExporter.export(queryset, fields, "pharmacy_movements.csv")


class LaboratoryExporter(CSVExporter):
    """Export spécifique laboratoire"""

    @staticmethod
    def export_examens(queryset):
        fields = [
            "patient__nom",
            "patient__prenom",
            "type_examen__nom",
            "medecin__user__last_name",
            "date_prescription",
            "date_prelevement",
            "date_resultat",
            "statut",
        ]
        return CSVExporter.export(queryset, fields, "laboratory_exams.csv")


class BillingExporter(CSVExporter):
    """Export spécifique facturation"""

    @staticmethod
    def export_factures(queryset):
        fields = [
            "numero_facture",
            "patient__nom",
            "patient__prenom",
            "montant_total",
            "montant_apres_reduction",
            "reduction_appliquee",
            "statut",
            "date_creation",
            "date_echeance",
        ]
        return CSVExporter.export(queryset, fields, "billing_invoices.csv")

    @staticmethod
    def export_paiements(queryset):
        fields = [
            "id",
            "facture__numero_facture",
            "facture__patient__nom",
            "facture__patient__prenom",
            "montant",
            "mode_paiement",
            "reference",
            "date_paiement",
            "est_valide",
        ]
        return CSVExporter.export(queryset, fields, "billing_payments.csv")
