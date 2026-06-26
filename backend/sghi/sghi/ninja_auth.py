"""Authentification globale Django Ninja — session Django ou JWT Bearer."""
from sghi.api_auth import get_request_user


class GlobalAPIAuth:
    """Exige un utilisateur authentifié sur tous les endpoints sauf auth=None."""

    def __call__(self, request):
        return get_request_user(request)
