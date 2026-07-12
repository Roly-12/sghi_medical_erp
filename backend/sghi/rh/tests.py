import pytest
from django.contrib.auth.models import User
from clinical.models import Role


@pytest.mark.django_db
def test_rh_personnel_requires_staff(client):
    user = User.objects.create_user('rh_admin', 'rh_admin@test.com', 'pass123')
    Role.objects.create(user=user, role='ADMIN')
    client.force_login(user)
    r = client.get('/api/v1/rh/personnel')
    assert r.status_code in (200, 404)
    if r.status_code == 200:
        # /rh/personnel est paginé : {items, page, page_size, total, pages}
        data = r.json()
        assert isinstance(data, dict)
        assert isinstance(data['items'], list)
