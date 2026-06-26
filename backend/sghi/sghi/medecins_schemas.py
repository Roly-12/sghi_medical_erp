# backend/sghi/medecins_schemas.py
from ninja import Schema
from typing import Optional

class MedecinUpdateSchema(Schema):
    nom: Optional[str] = None
    prenom: Optional[str] = None
    specialite: Optional[str] = None
    telephone: Optional[str] = None
    email: Optional[str] = None
    numero_ordre: Optional[str] = None
    est_actif: Optional[bool] = None
    est_visible_portail: Optional[bool] = None