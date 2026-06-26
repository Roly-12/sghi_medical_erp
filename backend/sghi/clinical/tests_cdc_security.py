"""Tests CdC — audit immuable, scan fichiers."""
import pytest
from django.core.files.base import ContentFile

from clinical.models import AuditLog


@pytest.mark.django_db
def test_audit_log_immutable_on_update():
    log = AuditLog.objects.create(
        action='TEST', path='/test', method='GET', message='x',
    )
    log.message = 'changed'
    with pytest.raises(ValueError, match='immuable'):
        log.save()


@pytest.mark.django_db
def test_audit_log_immutable_on_delete():
    log = AuditLog.objects.create(
        action='TEST', path='/test', method='GET', message='x',
    )
    with pytest.raises(ValueError, match='immuable'):
        log.delete()


@pytest.mark.django_db
def test_audit_queryset_delete_blocked():
    AuditLog.objects.create(action='A', path='/a', method='GET')
    with pytest.raises(ValueError, match='immuable'):
        AuditLog.objects.all().delete()


def test_scan_rejects_executable_signature():
    from sghi.file_security import scan_file_content
    ok, msg = scan_file_content(b'MZ fake exe', 'evil.exe')
    assert ok is False


def test_encrypt_roundtrip():
    from sghi.file_security import encrypt_bytes_at_rest, decrypt_bytes_at_rest
    raw = b'dossier medical secret'
    enc = encrypt_bytes_at_rest(raw)
    assert decrypt_bytes_at_rest(enc) == raw
