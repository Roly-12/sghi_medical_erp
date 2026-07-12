from django.db.models.signals import post_save
from django.dispatch import receiver

from clinical.models import Role
from clinical.role_sync import sync_profiles_for_role


@receiver(post_save, sender=Role)
def on_role_saved(sender, instance, **kwargs):
    # Ne jamais faire remonter une exception technique à l'interface admin.
    sync_profiles_for_role(instance.user, instance.role)
