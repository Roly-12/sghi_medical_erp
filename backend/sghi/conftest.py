"""Pytest — cache LocMem par défaut (évite Redis local incompatible en dev/test)."""
import pytest


@pytest.fixture(autouse=True)
def _force_locmem_cache_for_tests(settings):
    """Les tests auth/brute-force utilisent le cache ; pas de Redis requis en CI/local."""
    if not __import__('os').environ.get('PYTEST_USE_REDIS', '').lower() in ('1', 'true', 'yes'):
        settings.CACHES = {
            'default': {
                'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
            }
        }
