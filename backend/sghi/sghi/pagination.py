"""Pagination standard CdC (performance < 2s)."""
from typing import Any


def paginate_queryset(qs, page: int = 1, page_size: int = 25):
    page = max(1, page)
    page_size = min(max(1, page_size), 100)
    total = qs.count()
    start = (page - 1) * page_size
    items = list(qs[start:start + page_size])
    return {
        'items': items,
        'page': page,
        'page_size': page_size,
        'total': total,
        'pages': (total + page_size - 1) // page_size if page_size else 0,
    }
