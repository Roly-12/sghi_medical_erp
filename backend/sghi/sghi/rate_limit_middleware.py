"""Rate limiting anti brute-force sur les routes d'authentification."""
from django.http import JsonResponse

from sghi.brute_force_protection import (
    get_client_ip,
    increment_ip_rate_limit,
    lockout_message,
    match_protected_route,
)


class RateLimitMiddleware:
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        if request.method not in ("POST", "PUT", "PATCH"):
            return self.get_response(request)

        matched = match_protected_route(request.path)
        if not matched:
            return self.get_response(request)

        route, _limit, _window = matched
        ip = get_client_ip(request)
        blocked, retry = increment_ip_rate_limit(route, ip)
        if blocked:
            return JsonResponse(
                {
                    "success": False,
                    "error": lockout_message(retry, "cette adresse IP"),
                    "retry_after": retry,
                },
                status=429,
            )
        return self.get_response(request)
