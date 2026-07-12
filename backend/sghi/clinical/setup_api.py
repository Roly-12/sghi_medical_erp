"""Première installation via l'interface web (base vide, aucun compte)."""
from ninja import Router, Schema
from ninja.errors import HttpError

from clinical.bootstrap_admin import create_super_admin_user, system_needs_setup

router = Router(auth=None)


class SetupStatusOut(Schema):
    needs_setup: bool


class BootstrapSetupSchema(Schema):
    email: str
    password: str
    nom: str = "Administrateur"
    prenom: str = "SGHI"


@router.get("/setup/status", response=SetupStatusOut)
def setup_status(request):
    return {"needs_setup": system_needs_setup()}


@router.post("/setup/bootstrap", auth=None)
def setup_bootstrap(request, payload: BootstrapSetupSchema):
    if not system_needs_setup():
        raise HttpError(403, "L'installation a déjà été effectuée. Connectez-vous.")

    try:
        user = create_super_admin_user(
            email=payload.email,
            password=payload.password,
            nom=payload.nom,
            prenom=payload.prenom,
        )
    except ValueError as exc:
        raise HttpError(400, str(exc)) from exc
    except PermissionError as exc:
        raise HttpError(403, str(exc)) from exc

    from sghi.api import _complete_login_response

    return _complete_login_response(request, user)
