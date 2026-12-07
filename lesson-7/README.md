# Lesson 7: Django в Kubernetes (EKS) через Helm

Terraform створює в AWS мережу, ECR-репозиторій і кластер EKS. Helm-чарт розгортає в кластері Django-застосунок із теми 4 (код у папці [`django/`](../django)).

## Структура

```
lesson-7/
├── main.tf              # провайдер і підключення модулів
├── backend.tf           # бекенд S3 + DynamoDB
├── outputs.tf           # загальні виводи
├── modules/
│   ├── s3-backend/      # S3-бакет і таблиця DynamoDB для стейту
│   ├── vpc/             # VPC, 3 публічні та 3 приватні підмережі, IGW, NAT
│   ├── ecr/             # ECR-репозиторій
│   └── eks/             # кластер, вузли, IAM-ролі, доповнення
└── charts/django-app/
    ├── Chart.yaml
    ├── values.yaml      # образ, сервіс, змінні середовища, autoscaler
    └── templates/
        ├── deployment.yaml   # Django, змінні через envFrom
        ├── service.yaml      # LoadBalancer
        ├── hpa.yaml          # 2–6 подів, поріг CPU 70%
        ├── configmap.yaml    # змінні середовища з теми 4
        ├── secret.yaml       # пароль БД і ключ Django
        ├── migrate-job.yaml  # міграції після install/upgrade
        └── postgres.yaml     # PostgreSQL із диском EBS
```

## Модуль eks

- кластер Kubernetes 1.37 у VPC з модуля `vpc`;
- 2 вузли `t3.medium` у приватних підмережах (максимум 3);
- доповнення: `metrics-server` (метрики CPU для HPA), `aws-ebs-csi-driver` (диск для PostgreSQL), `eks-pod-identity-agent` (IAM-роль для EBS-драйвера).

## Вимоги

Terraform 1.5+, AWS CLI з доступом до акаунта, Docker, kubectl, Helm.

Регіон — `eu-north-1`, бо права навчального AWS-акаунта не дозволяють створювати ресурси в `us-west-2`. Ім'я S3-бакета унікальне в межах усього AWS: для іншого акаунта змініть його в `main.tf` і `backend.tf`.

Усі команди виконуються з папки `lesson-7`.

## 1. Інфраструктура

Бакета для стейту ще немає, тому спочатку створіть його з локальним стейтом, а потім перенесіть стейт в S3:

```bash
mv backend.tf backend.tf.off
terraform init
terraform apply -target=module.s3_backend

mv backend.tf.off backend.tf
terraform init -migrate-state

terraform plan
terraform apply
```

Створення кластера триває 10–15 хвилин.

## 2. Доступ до кластера

```bash
aws eks update-kubeconfig --region eu-north-1 --name lesson-7-eks
kubectl get nodes
```

## 3. Образ в ECR

```bash
ECR_URL=$(terraform output -raw ecr_repository_url)

aws ecr get-login-password --region eu-north-1 |
  docker login --username AWS --password-stdin "${ECR_URL%%/*}"

docker build --platform linux/amd64 -t "$ECR_URL:1.0.0" ../django
docker push "$ECR_URL:1.0.0"
```

## 4. Застосунок

```bash
helm upgrade --install django-app charts/django-app \
  --set image.repository="$ECR_URL" --wait
```

Адреса застосунку (DNS балансувальника починає працювати за 2–3 хвилини):

```bash
kubectl get service django-app -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}{"\n"}'
```

Сторінка показує версію PostgreSQL і лічильник відвідувань із бази.

## 5. Перевірка

```bash
kubectl get pods,service,hpa,configmap
kubectl exec deploy/django-app -- env | grep -E 'POSTGRES_HOST|DJANGO_ALLOWED_HOSTS'
```

Масштабування під навантаженням:

```bash
kubectl create deployment load --image=busybox:1.37 --replicas=3 -- \
  sh -c 'while true; do wget -q -O /dev/null --header "Host: localhost" http://django-app/; done'

kubectl get hpa django-app --watch

kubectl delete deployment load
```

Під навантаженням кількість подів зростає до 6, а приблизно через 5 хвилин після його зупинки повертається до 2.

## Змінні середовища

Змінні з теми 4 задані в `values.yaml` у секції `config` і потрапляють у ConfigMap. `POSTGRES_PASSWORD` і `DJANGO_SECRET_KEY` зберігаються окремо в Secret: Helm генерує їх під час першого встановлення і не змінює під час оновлень.

## Видалення

Спочатку видаліть застосунок, щоб Kubernetes прибрав балансувальник і диск EBS. Інакше вони залишаться в акаунті й заблокують видалення VPC.

```bash
helm uninstall django-app --wait
kubectl get pv    # список має бути порожнім

mv backend.tf backend.tf.off
terraform init -migrate-state
terraform destroy
mv backend.tf.off backend.tf
```

Кластер, вузли, NAT Gateway і балансувальник оплачуються погодинно, тож видаляйте ресурси одразу після перевірки.
