from django.apps import AppConfig


class ClinicalConfig(AppConfig):
    name = 'clinical'

    def ready(self):
        import clinical.signals  # noqa: F401
