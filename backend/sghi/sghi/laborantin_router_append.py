
# ========== LABORANTIN ENDPOINTS ==========
from billing import api


try:
    from clinical.laborantin_api import router as laborantin_router
    api.add_router("/laborantin/", laborantin_router)
except ImportError as e:
    print(f"Laborantin router non disponible: {e}")
