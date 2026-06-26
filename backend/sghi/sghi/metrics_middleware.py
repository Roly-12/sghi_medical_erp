"""Compteurs Prometheus pour requêtes HTTP (CdC observabilité)."""
import time

from django.utils.deprecation import MiddlewareMixin

# Compteurs en mémoire (exposés via /api/metrics)
_COUNTERS = {
    'requests_total': 0,
    'errors_5xx': 0,
    'duration_sum': 0.0,
    'duration_count': 0,
}


def get_metrics_snapshot():
    return dict(_COUNTERS)


class PrometheusMetricsMiddleware(MiddlewareMixin):
    def process_request(self, request):
        request._sghi_metrics_start = time.perf_counter()

    def process_response(self, request, response):
        start = getattr(request, '_sghi_metrics_start', None)
        if start is not None and request.path.startswith('/api'):
            elapsed = time.perf_counter() - start
            _COUNTERS['requests_total'] += 1
            _COUNTERS['duration_sum'] += elapsed
            _COUNTERS['duration_count'] += 1
            if response.status_code >= 500:
                _COUNTERS['errors_5xx'] += 1
        return response
