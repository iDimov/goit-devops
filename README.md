# goit-devops

DevOps course homework. Each lesson is in its own `lesson-N` branch.

## Lesson 4: Django + PostgreSQL + Nginx

```
docker-compose up -d
```

Open http://localhost. The page shows the PostgreSQL version and a visit counter stored in the database.

| Service | Role |
|---------|------|
| `nginx` | reverse proxy, port 80 |
| `web`   | Django on Gunicorn, internal port 8000 |
| `db`    | PostgreSQL 17, data in the `postgres_data` volume |

To change the default credentials, copy `.env.example` to `.env` before the first start.

Create an admin user for http://localhost/admin/:

```
docker-compose exec web python manage.py createsuperuser
```
