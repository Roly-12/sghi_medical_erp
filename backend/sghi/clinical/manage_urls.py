from django.urls import path
from . import manage_views

app_name = "manage"

urlpatterns = [
    path("", manage_views.home_redirect, name="home"),
    path("login/", manage_views.login_view, name="login"),
    path("logout/", manage_views.logout_view, name="logout"),
    path("verify-mfa/", manage_views.verify_mfa_view, name="verify_mfa"),
    path("dashboard/", manage_views.dashboard, name="dashboard"),
    path("patients/", manage_views.patient_list, name="patients"),
    path("medecins/", manage_views.medecin_list, name="medecins"),
    path("rendez-vous/", manage_views.rendez_vous_list, name="rendez_vous"),
    path("infrastructure/", manage_views.infrastructure_view, name="infrastructure"),
    path("lits/", manage_views.lit_list, name="lits"),
    path(
        "hospitalisations/", manage_views.hospitalisation_list, name="hospitalisations"
    ),
    path("prescriptions/", manage_views.prescriptions_view, name="prescriptions"),
    path("pharmacie/", manage_views.pharmacy_inventory, name="pharmacy"),
    path(
        "pharmacie/fournisseurs/",
        manage_views.pharmacy_fournisseurs_view,
        name="pharmacy_fournisseurs",
    ),
    path("laboratoire/", manage_views.laboratory_view, name="laboratory"),
    path("facturation/", manage_views.billing_view, name="billing"),
    path(
        "facturation/<int:facture_id>/imprimer/",
        manage_views.print_facture,
        name="print_facture",
    ),
    path("patients/imprimer/", manage_views.print_patients, name="print_patients"),
    path("medecins/imprimer/", manage_views.print_medecins, name="print_medecins"),
    path(
        "rendez-vous/imprimer/",
        manage_views.print_rendez_vous,
        name="print_rendez_vous",
    ),
    path("rh/", manage_views.rh_view, name="rh"),
    path("administration/", manage_views.administration_view, name="administration"),
    path("audit/", manage_views.audit_view, name="audit"),
    path("parametres/", manage_views.settings_view, name="settings"),
    path("users/", manage_views.admin_users_view, name="admin_users"),
]
