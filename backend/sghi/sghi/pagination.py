"""Pagination standard CdC (performance < 2s)."""
from typing import Any, List, Generic, TypeVar, Optional
from pydantic import BaseModel

T = TypeVar('T')


def paginate_queryset(qs, page: int = 1, page_size: int = 25):
    """Pagine un queryset avec limite par défaut de 100 items."""
    page = max(1, page)
    page_size = min(max(1, page_size), 100)  # 🔐 Limite max à 100 pour éviter DoS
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


class PaginatedResponse(BaseModel, Generic[T]):
    """Response paginée réutilisable pour toutes les listes."""
    items: List[T]
    page: int
    page_size: int
    total: int
    pages: int
    
    @property
    def has_next(self) -> bool:
        return self.page < self.pages
    
    @property
    def has_prev(self) -> bool:
        return self.page > 1
