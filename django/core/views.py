from django.db import connection
from django.http import HttpResponse
from django.shortcuts import render

from .models import Visit


def index(request):
    Visit.objects.create()
    with connection.cursor() as cursor:
        cursor.execute('SHOW server_version')
        db_version = cursor.fetchone()[0]
    return render(request, 'core/index.html', {
        'db_version': db_version,
        'visits': Visit.objects.count(),
    })


def health(request):
    connection.ensure_connection()
    return HttpResponse('ok')
