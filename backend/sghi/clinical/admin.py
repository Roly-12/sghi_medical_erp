from django.contrib import admin
from .models import AuditLog


@admin.register(AuditLog)
class AuditLogAdmin(admin.ModelAdmin):
    list_display = ('created_at', 'user', 'role', 'action', 'path', 'method', 'status_code')
    list_filter = ('action', 'method', 'status_code', 'role')
    search_fields = ('user__username', 'path', 'action', 'message')
    readonly_fields = [
        'user', 'role', 'action', 'path', 'method', 'object_type', 'object_id',
        'message', 'data', 'ip_address', 'user_agent', 'status_code', 'created_at'
    ]

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
