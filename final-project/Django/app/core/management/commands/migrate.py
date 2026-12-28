from django.core.management.commands.migrate import Command as MigrateCommand
from django.db import connection

LOCK_ID = 1


class Command(MigrateCommand):
    """Runs migrations under a PostgreSQL lock, because several pods can start at once."""

    def handle(self, *args, **options):
        with connection.cursor() as cursor:
            cursor.execute('SELECT pg_advisory_lock(%s)', [LOCK_ID])
        try:
            super().handle(*args, **options)
        finally:
            with connection.cursor() as cursor:
                cursor.execute('SELECT pg_advisory_unlock(%s)', [LOCK_ID])
