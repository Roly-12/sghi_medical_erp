"""Rate limiting basique anti brute-force (CdC §5)."""
import time
from django.core.cache import cache
from django.http import JsonResponse


class RateLimitMiddleware:
    LIMITS = {
        '/api/v1/login': (10, 60),
        '/api/v1/verify-mfa': (5, 60),
    }

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        path = request.path.rstrip('/')
        for prefix, (limit, window) in self.LIMITS.items():
            if path.endswith(prefix.rstrip('/')) or path == prefix.rstrip('/'):
                ip = request.META.get('REMOTE_ADDR', 'unknown')
                key = f'rl:{prefix}:{ip}'
                data = cache.get(key, {'count': 0, 'start': time.time()})
                if time.time() - data['start'] > window:
                    data = {'count': 0, 'start': time.time()}
                data['count'] += 1
                cache.set(key, data, window)
                if data['count'] > limit:
                    return JsonResponse(
                        {'success': False, 'error': 'Trop de requêtes — réessayez plus tard'},
                        status=429,
                    )
                break
        return self.get_response(request)
