# Фінальний проєкт: DevOps-інфраструктура на AWS

Terraform розгортає в AWS кластер Kubernetes, базу даних, CI/CD і моніторинг. Після `git push` у код Django-застосунку нова версія з'являється в кластері без ручних дій.

## Архітектура

```mermaid
flowchart LR
    dev[Розробник] -->|git push| src[(goit-devops)]
    user[Користувач] --> lb[Load Balancer]

    subgraph vpc[VPC]
        lb
        subgraph eks[EKS, приватні підмережі]
            jenkins[Jenkins + Kaniko]
            argo[Argo CD]
            app[Django, 2–6 подів]
            mon[Prometheus + Grafana]
        end
        rds[(RDS PostgreSQL)]
    end

    src -->|новий коміт| jenkins
    jenkins -->|образ| ecr[(ECR)]
    jenkins -->|новий тег| gitops[(goit-devops-gitops)]
    gitops --> argo -->|синхронізація| app
    ecr -->|образ| app
    lb --> app --> rds
    mon -.->|метрики| app
```

**CI/CD:**

1. Jenkins помічає новий коміт у гілці `final-project` і запускає [`Jenkinsfile`](Django/Jenkinsfile).
2. Kaniko збирає образ і пушить його в ECR з хешем коміту як тегом.
3. Jenkins записує новий тег у репозиторій [goit-devops-gitops](https://github.com/iDimov/goit-devops-gitops).
4. Argo CD бачить зміну в Git і оновлює застосунок.

## Структура

```
final-project/
├── main.tf              # провайдери та підключення модулів
├── variables.tf         # токен GitHub та інші змінні
├── backend.tf           # бекенд S3 + DynamoDB
├── outputs.tf           # команди доступу та паролі
├── modules/
│   ├── s3-backend/      # S3-бакет і таблиця DynamoDB для стейту
│   ├── vpc/             # 3 публічні та 3 приватні підмережі, IGW, NAT
│   ├── ecr/             # репозиторій образів
│   ├── eks/             # кластер, вузли, EBS CSI driver, metrics-server
│   ├── rds/             # RDS або Aurora
│   ├── jenkins/         # Jenkins, job, доступ Kaniko до ECR
│   ├── argo_cd/         # Argo CD та Application
│   └── monitoring/      # Prometheus і Grafana
├── charts/django-app/   # початкова версія чарта для GitOps-репозиторію
└── Django/
    ├── app/             # код застосунку
    ├── nginx/           # конфігурація для локального запуску
    ├── Dockerfile
    ├── Jenkinsfile
    └── docker-compose.yaml
```

## Безпека

- **VPC:** вузли, поди та база працюють у приватних підмережах. З інтернету доступні лише застосунок через балансувальник і API кластера, який вимагає автентифікації AWS.
- **Security Groups:** до бази можна підключитися тільки з кластера і тільки на порт 5432.
- **IAM:** Kaniko та EBS CSI driver мають власні ролі (EKS Pod Identity). Kaniko може пушити лише в один ECR-репозиторій.
- **Доступ до сервісів:** Jenkins, Argo CD і Grafana відкриваються тільки через `kubectl port-forward`.
- **Argo CD:** може розгортати лише ConfigMap, Service, Deployment і HPA, тільки в namespace `django-app` і тільки з GitOps-репозиторію.
- **Секрети:** паролі генеруються автоматично, у Git їх немає. Вони є у стейті Terraform, тому бакет зашифрований і закритий від публічного доступу.

## Вимоги

- Terraform 1.5+, AWS CLI з доступом до акаунта, kubectl.
- [Fine-grained токен GitHub](https://github.com/settings/personal-access-tokens/new) з доступом лише до `goit-devops-gitops` і правом **Contents: Read and write**.

Регіон — `eu-north-1`. Для іншого акаунта змініть ім'я S3-бакета в `main.tf` і `backend.tf`, а також `source_repo_url`, `gitops_repo_url` і `github_username` у `variables.tf`.

## 1. Розгортання

Усі команди виконуються з папки `final-project`.

```bash
read -rs TF_VAR_github_token && export TF_VAR_github_token
```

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

Підключення до кластера і перевірка стану:

```bash
aws eks update-kubeconfig --region eu-north-1 --name final-project-eks

kubectl get all -n jenkins
kubectl get all -n argocd
kubectl get all -n monitoring
kubectl get all -n django-app
```

## 2. Доступ до сервісів

Логін усюди `admin`. Кожен port-forward запускайте в окремому терміналі.

| Сервіс | Команда | Адреса | Пароль |
|---|---|---|---|
| Jenkins | `kubectl port-forward svc/jenkins 8080:8080 -n jenkins` | http://localhost:8080 | `terraform output -raw jenkins_admin_password` |
| Argo CD | `kubectl port-forward svc/argocd-server 8081:443 -n argocd` | https://localhost:8081 | `terraform output -raw argo_cd_admin_password` |
| Grafana | `kubectl port-forward svc/grafana 3000:80 -n monitoring` | http://localhost:3000 | `terraform output -raw grafana_admin_password` |

Argo CD використовує самопідписаний сертифікат, тому браузер покаже попередження.

Адреса застосунку:

```bash
kubectl get service django-app -n django-app -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}{"\n"}'
```

## 3. Перевірка CI/CD

1. **Jenkins:** job `django-app` запускається автоматично протягом 2 хвилин. У **Console Output** мають бути рядки `Pushed ...` і `main -> main`.
2. **Argo CD:** застосунок `django-app` має бути у стані **Synced** і **Healthy**. До завершення першої збірки образу ще немає, тому стан буде **Degraded** або **Progressing**.
3. **Повний цикл:** змініть заголовок у `Django/app/core/templates/core/index.html`, запуште коміт у гілку `final-project` і оновіть сторінку застосунку через кілька хвилин.

Якщо токен GitHub змінився, після `terraform apply` перезапустіть Jenkins, щоб він прочитав новий:

```bash
kubectl rollout restart statefulset jenkins -n jenkins
```

## 4. Моніторинг

У Grafana відкрийте **Dashboards**:

- **Kubernetes / Compute Resources / Namespace (Pods)**, namespace `django-app` — CPU і пам'ять застосунку;
- **Kubernetes / Compute Resources / Cluster** — навантаження всього кластера;
- **Node Exporter / Nodes** — стан вузлів.

## 5. Автомасштабування

HPA тримає від 2 до 6 подів і додає нові, коли середнє навантаження CPU перевищує 70%.

```bash
kubectl create deployment load -n django-app --image=busybox:1.37 --replicas=3 -- \
  sh -c 'while true; do wget -q -O /dev/null --header "Host: localhost" http://django-app/; done'

kubectl get hpa django-app -n django-app --watch

kubectl delete deployment load -n django-app
```

Зростання кількості подів видно і в Grafana.

## База даних

За замовчуванням створюється RDS PostgreSQL. Aurora вмикається змінною:

```bash
terraform apply -var use_aurora=true
```

Перемикання видаляє стару базу разом із даними. Безкоштовний план AWS не дозволяє звичайні кластери Aurora і зберігає резервні копії RDS не довше 1 дня. Усі параметри модуля описано в [`modules/rds/variables.tf`](modules/rds/variables.tf).

## Локальний запуск застосунку

```bash
cd Django
docker compose up -d --build
```

Застосунок відкриється на http://localhost.

## 6. Видалення

Спочатку видаліть застосунки, щоб Kubernetes прибрав балансувальник і диски EBS:

```bash
terraform destroy -target=module.argo_cd -target=module.jenkins -target=module.monitoring
kubectl get pv    # зачекайте, доки список стане порожнім
```

Потім поверніть стейт на локальний диск і видаліть решту. Разом з усім видаляються S3-бакет і таблиця DynamoDB, тому для нового розгортання повторіть крок 1 повністю.

```bash
mv backend.tf backend.tf.off
terraform init -migrate-state
terraform destroy
mv backend.tf.off backend.tf
```

Кластер, вузли, NAT Gateway, балансувальник і база оплачуються погодинно, тож видаляйте ресурси одразу після перевірки.
