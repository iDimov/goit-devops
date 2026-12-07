# Lesson 5: інфраструктура AWS на Terraform

Terraform створює в регіоні `us-west-2`:

- S3-бакет і таблицю DynamoDB для зберігання та блокування стейту;
- VPC з 3 публічними та 3 приватними підмережами;
- ECR-репозиторій для Docker-образів.

## Структура

```
lesson-5/
├── main.tf          # провайдер і підключення модулів
├── backend.tf       # бекенд S3 + DynamoDB
├── outputs.tf       # загальні виводи
└── modules/
    ├── s3-backend/  # S3-бакет і таблиця DynamoDB
    ├── vpc/         # мережа та маршрутизація
    └── ecr/         # ECR-репозиторій
```

## Модулі

**s3-backend** створює бакет для стейт-файлів і таблицю DynamoDB з ключем `LockID`, яка не дає запустити два `apply` одночасно. У бакеті ввімкнено версіювання та шифрування, публічний доступ закрито.

**vpc** створює VPC `10.0.0.0/16` і по одній публічній та приватній підмережі в кожній із 3 зон доступності. Публічні підмережі виходять в інтернет через Internet Gateway, приватні — через NAT Gateway. NAT Gateway один на всі приватні підмережі, щоб зменшити витрати.

**ecr** створює репозиторій зі скануванням образів під час push. Політика доступу дозволяє push і pull лише з поточного AWS-акаунта.

## Вимоги

- Terraform 1.5 або новіший;
- AWS CLI з налаштованим доступом до акаунта.

Ім'я S3-бакета унікальне в межах усього AWS. Для запуску в іншому акаунті змініть його в `main.tf` і `backend.tf`.

## Перший запуск

Бакета і таблиці ще немає, тому спочатку їх треба створити з локальним стейтом, а потім перенести стейт в S3.

```bash
mv backend.tf backend.tf.off
terraform init
terraform apply -target=module.s3_backend

mv backend.tf.off backend.tf
terraform init -migrate-state

terraform plan
terraform apply
```

## Звичайна робота

```bash
terraform init      # завантажити провайдери, підключити бекенд
terraform plan      # переглянути зміни
terraform apply     # застосувати зміни
terraform output    # показати виводи
```

## Видалення

`terraform destroy` видаляє і бакет зі стейтом, тому спочатку поверніть стейт на локальний диск:

```bash
mv backend.tf backend.tf.off
terraform init -migrate-state
terraform destroy
mv backend.tf.off backend.tf
```

Після цього для нового розгортання повторіть кроки з розділу «Перший запуск».

NAT Gateway оплачується погодинно, тож видаляйте ресурси одразу після перевірки.
