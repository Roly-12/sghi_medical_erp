"""Synchronise les profils Patient / Médecin selon le rôle utilisateur."""
from django.contrib.auth.models import User
from django.db.models.deletion import ProtectedError

STAFF_ROLE_CODES = {
    'SUPER_ADMIN', 'ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER',
    'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE',
}

MEDECIN_BLOCK_MESSAGE = (
    "Ce compte médecin est lié à des hospitalisations ou rendez-vous. "
    "Réaffectez ou clôturez ces dossiers avant de changer le rôle ou supprimer le compte."
)


def medecin_has_protected_refs(medecin) -> bool:
    from clinical.models import Hospitalisation, RendezVous

    if not medecin:
        return False
    if Hospitalisation.objects.filter(medecin_referent=medecin).exists():
        return True
    if RendezVous.objects.filter(medecin=medecin).exists():
        return True
    return False


def _remove_medecin_profile(user) -> str | None:
    medecin = getattr(user, 'medecin_profile', None)
    if not medecin:
        return None
    if medecin_has_protected_refs(medecin):
        return MEDECIN_BLOCK_MESSAGE
    try:
        medecin.delete()
    except ProtectedError:
        return MEDECIN_BLOCK_MESSAGE
    return None


def sync_profiles_for_role(user: User, role_code: str, *, specialite: str = 'Médecine générale') -> str | None:
    """Crée ou retire les profils métier cohérents avec le rôle. Retourne un message d'erreur éventuel."""
    from clinical.models import Patient, Medecin

    role_code = (role_code or 'PATIENT').upper()
    user.is_staff = role_code != 'PATIENT'
    user.save(update_fields=['is_staff'])

    email = (user.email or user.username or '').strip().lower()

    if role_code == 'MEDECIN':
        Patient.objects.filter(user=user).update(user=None)
        Medecin.objects.update_or_create(
            user=user,
            defaults={
                'specialite': specialite or 'Médecine générale',
                'telephone': '',
                'email': email or f'{user.username}@local',
                'est_visible_portail': True,
                'est_actif': True,
            },
        )
        return None

    if role_code == 'PATIENT':
        err = _remove_medecin_profile(user)
        if err:
            return err
        existing = Patient.objects.filter(email__iexact=email, user__isnull=True).first()
        if existing:
            existing.user = user
            if user.last_name:
                existing.nom = user.last_name
            if user.first_name:
                existing.prenom = user.first_name
            existing.save(update_fields=['user', 'nom', 'prenom'])
        else:
            Patient.objects.update_or_create(
                user=user,
                defaults={
                    'nom': user.last_name or 'Patient',
                    'prenom': user.first_name or 'Nouveau',
                    'telephone': '',
                    'email': email or None,
                },
            )
        return None

    if role_code in STAFF_ROLE_CODES:
        Patient.objects.filter(user=user).update(user=None)
        if role_code != 'MEDECIN':
            return _remove_medecin_profile(user)
    return None
