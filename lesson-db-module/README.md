# Lesson DB module: універсальний Terraform-модуль для баз даних

Модуль [`modules/rds`](modules/rds) створює звичайну базу RDS або кластер Aurora. Режим перемикає одна змінна `use_aurora`, решта налаштувань спільна.

| `use_aurora` | `engine = "postgres"` | `engine = "mysql"` |
|---|---|---|
| `false` | RDS PostgreSQL | RDS MySQL |
| `true` | Aurora PostgreSQL | Aurora MySQL |

## Що створює модуль

| Ресурс | RDS | Aurora |
|---|---|---|
| DB Subnet Group | ✔ | ✔ |
| Security Group з доступом лише до порту бази | ✔ | ✔ |
| DB Parameter Group | ✔ | ✔ |
| `aws_db_instance` | ✔ | |
| `aws_rds_cluster`, Cluster Parameter Group | | ✔ |
| Writer | | ✔ |
| Reader | | якщо `multi_az = true` |

Дані зашифровані, публічного доступу до бази немає. Пароль генерує AWS і зберігає в Secrets Manager, тому його немає ні в коді, ні в стейті Terraform.

Файли модуля:

```
modules/rds/
├── rds.tf         # база RDS
├── aurora.tf      # кластер Aurora
├── shared.tf      # спільні ресурси та вибір engine
├── variables.tf
└── outputs.tf
```

## Приклад використання

Мінімальний варіант, RDS PostgreSQL:

```hcl
module "rds" {
  source = "./modules/rds"
  name   = "app-db"

  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = ["10.0.0.0/16"]
}
```

Aurora MySQL для продакшну:

```hcl
module "orders_db" {
  source     = "./modules/rds"
  name       = "orders-db"
  use_aurora = true

  engine         = "mysql"
  engine_version = "<повна версія>"
  instance_class = "db.r8g.large"
  multi_az       = true

  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = [aws_security_group.app.id]

  parameters = {
    max_connections = { value = "500" }
  }

  backup_retention_period = 30
  deletion_protection     = true
}
```

Модуль можна підключити кілька разів, якщо `name` у кожної бази свій.

## Як змінити базу

| Що змінити | Як |
|---|---|
| RDS на Aurora | `use_aurora = true` |
| PostgreSQL на MySQL | `engine = "mysql"` |
| Версію | `engine_version = "..."`, повна версія зі списку нижче |
| Клас інстансу | `instance_class = "db.t4g.large"` |
| Відмовостійкість | `multi_az = true` |
| Параметри бази | `parameters = { work_mem = { value = "16384" } }` |

Доступні версії:

```bash
aws rds describe-db-engine-versions --engine aurora-postgresql \
  --query 'DBEngineVersions[].EngineVersion' --output text
```

Назви engine для команди: `postgres`, `mysql`, `aurora-postgresql`, `aurora-mysql`.

Важливо:

- Зміна `use_aurora` або `engine` **видаляє стару базу і створює нову порожню**. Дані потрібно перенести окремо.
- Для нової мажорної версії додайте `allow_major_version_upgrade = true`.
- Без `apply_immediately = true` частина змін застосується лише у вікно обслуговування.
- У продакшні вказуйте `engine_version` явно. Значення `null` бере поточну версію AWS за замовчуванням, а вона з часом змінюється.
- Aurora не підтримує класи `db.t4g.micro` і `db.t4g.small`.
- Безкоштовний план AWS (Free plan) має обмеження: резервні копії RDS зберігаються не довше 1 дня, а звичайний кластер Aurora створити не можна (помилка `FreeTierRestrictionError`). Тому в `main.tf` задано `backup_retention_period = 1`, а для `use_aurora = true` потрібен платний план.

## Змінні

Обов'язкові: `name`, `vpc_id`, `subnet_ids`.

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `name` | `string` | — | Ідентифікатор бази та префікс для пов'язаних ресурсів |
| `use_aurora` | `bool` | `false` | `true` — кластер Aurora, `false` — одна база RDS |
| `engine` | `string` | `"postgres"` | Тип БД: `postgres` або `mysql` |
| `engine_version` | `string` | `null` | Повна версія. `null` — версія AWS за замовчуванням |
| `instance_class` | `string` | `null` | Клас інстансу. `null` — `db.t4g.micro` для RDS, `db.t4g.medium` для Aurora |
| `multi_az` | `bool` | `false` | RDS: резервна копія в іншій зоні. Aurora: додатковий reader |
| `vpc_id` | `string` | — | VPC для Security Group |
| `subnet_ids` | `list(string)` | — | Приватні підмережі щонайменше у двох зонах доступності |
| `allowed_cidr_blocks` | `list(string)` | `[]` | CIDR-блоки, яким дозволено підключення |
| `allowed_security_group_ids` | `list(string)` | `[]` | Security Groups, яким дозволено підключення |
| `db_name` | `string` | `"app"` | Назва початкової бази |
| `username` | `string` | `"dbadmin"` | Головний користувач |
| `parameters` | `map(object)` | `{}` | Параметри бази, доповнюють або замінюють стандартні |
| `aurora_cluster_parameters` | `map(object)` | `{}` | Параметри рівня кластера, лише для Aurora |
| `allocated_storage` | `number` | `20` | Розмір диска в ГБ, лише для RDS |
| `max_allocated_storage` | `number` | `100` | Межа автоматичного збільшення диска в ГБ, лише для RDS. `0` — вимкнено |
| `backup_retention_period` | `number` | `7` | Скільки днів зберігати резервні копії |
| `deletion_protection` | `bool` | `false` | Заборонити видалення бази |
| `skip_final_snapshot` | `bool` | `false` | Не створювати знімок перед видаленням |
| `allow_major_version_upgrade` | `bool` | `false` | Дозволити перехід на нову мажорну версію |
| `apply_immediately` | `bool` | `false` | Застосовувати зміни одразу |

Елемент `parameters` має поля `value` (рядок) і `apply_method`: `immediate` (за замовчуванням) або `pending-reboot` для параметрів, які потребують перезавантаження.

### Стандартні параметри бази

| PostgreSQL | MySQL |
|---|---|
| `max_connections = 100` | `max_connections = 100` |
| `log_statement = ddl` | `slow_query_log = 1` |
| `work_mem = 8192` (КБ) | `sort_buffer_size = 524288` (байти) |

Параметрів `log_statement` і `work_mem` у MySQL немає, тому використано найближчі за змістом.

## Виводи

| Вивід | Опис |
|---|---|
| `endpoint` | Адреса для читання і запису |
| `reader_endpoint` | Адреса для читання, лише для Aurora |
| `port` | Порт: 5432 або 3306 |
| `db_name` | Назва початкової бази |
| `engine_version` | Engine і версія |
| `master_user_secret_arn` | Секрет із логіном і паролем |
| `security_group_id` | Security Group бази |

## Запуск

Потрібні Terraform 1.5+ і AWS CLI з доступом до акаунта. Команди виконуються з папки `lesson-db-module`. Ім'я S3-бакета унікальне в межах усього AWS: для іншого акаунта змініть його в `main.tf` і `backend.tf`.

Проєкт містить також Jenkins і Argo CD із теми 8-9, тому Terraform запитує їхні змінні:

```bash
read -rs TF_VAR_github_token && export TF_VAR_github_token
export TF_VAR_allowed_cidrs="[\"$(curl -s https://checkip.amazonaws.com)/32\"]"
```

Якщо потрібна лише база, замість токена GitHub можна ввести будь-який текст.

Спочатку створіть бакет для стейту і перенесіть у нього стейт:

```bash
mv backend.tf backend.tf.off
terraform init
terraform apply -target=module.s3_backend

mv backend.tf.off backend.tf
terraform init -migrate-state
```

Лише мережа та база, без кластера Kubernetes:

```bash
terraform apply -target=module.rds                       # RDS
terraform apply -target=module.rds -var use_aurora=true  # Aurora
```

Увесь проєкт:

```bash
terraform plan
terraform apply
```

Перевірка:

```bash
terraform output db_endpoint
terraform output db_engine_version

aws secretsmanager get-secret-value --region eu-north-1 \
  --secret-id "$(terraform output -raw db_master_user_secret_arn)" \
  --query SecretString --output text
```

База доступна лише з приватних підмереж VPC, тому підключайтеся до неї з кластера або інстансу в цій мережі.

## Видалення

Якщо встановлено весь проєкт, спочатку видаліть застосунки, щоб Kubernetes прибрав балансувальники та диски EBS:

```bash
terraform destroy -target=module.argo_cd -target=module.jenkins
kubectl get pv    # зачекайте, доки список стане порожнім
```

Потім поверніть стейт на локальний диск і видаліть решту:

```bash
mv backend.tf backend.tf.off
terraform init -migrate-state
terraform destroy
mv backend.tf.off backend.tf
```

База, NAT Gateway і кластер оплачуються погодинно, тож видаляйте ресурси одразу після перевірки.

## Решта проєкту

| Модуль | Призначення |
|---|---|
| `s3-backend` | S3-бакет і таблиця DynamoDB для стейту |
| `vpc` | Мережа: 3 публічні та 3 приватні підмережі |
| `ecr` | Репозиторій Docker-образів |
| `eks` | Кластер Kubernetes |
| `jenkins` | Jenkins і pipeline збірки образу |
| `argo_cd` | Argo CD і розгортання застосунку |

CI/CD детально описано в [README теми 8-9](https://github.com/iDimov/goit-devops/blob/lesson-8-9/lesson-8-9/README.md).
