from django.http import JsonResponse
from django.shortcuts import render


def handler404(request, exception=None):
    if request.path.startswith('/api/'):
        return JsonResponse({'success': False, 'error': 'Ressource introuvable.'}, status=404)
    return render(request, '404.html', status=404)


def handler500(request, *args, **kwargs):
    if request.path.startswith('/api/'):
        return JsonResponse({'success': False, 'error': 'Une erreur interne est survenue.'}, status=500)
    return render(request, '500.html', status=500)
