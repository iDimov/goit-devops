# Lesson 8-9: CI/CD з Jenkins, Helm, Terraform та Argo CD

Після `git push` у код Django-застосунку нова версія з'являється в кластері без ручних дій. Усю інфраструктуру, Jenkins і Argo CD встановлює Terraform.

## Схема CI/CD

```mermaid
flowchart LR
    dev[Розробник] -->|git push| src[(goit-devops<br/>код і Jenkinsfile)]
    src -->|перевірка кожні 2 хв| jenkins[Jenkins]
    jenkins -->|запускає| agent[Kubernetes Agent<br/>Kaniko + Git]
    agent -->|1. образ| ecr[(Amazon ECR)]
    agent -->|2. новий тег| gitops[(goit-devops-gitops<br/>Helm-чарт)]
    gitops -->|перевірка щохвилини| argo[Argo CD]
    argo -->|синхронізація| app[Django в EKS]
    ecr -->|образ| app
```

1. Jenkins помічає новий коміт у гілці `lesson-8-9` і запускає pipeline з [`Jenkinsfile`](Jenkinsfile).
2. Kaniko збирає образ із [`django/Dockerfile`](../django/Dockerfile) і пушить його в ECR. Тег образу — хеш коміту.
3. Контейнер Git записує новий тег у `charts/django-app/values.yaml` репозиторію [goit-devops-gitops](https://github.com/iDimov/goit-devops-gitops) і пушить зміну в `main`.
4. Argo CD бачить зміну в Git і оновлює застосунок у кластері.

## Структура

```
lesson-8-9/
├── main.tf              # провайдери та підключення модулів
├── variables.tf         # токен GitHub, дозволені IP-адреси
├── backend.tf           # бекенд S3 + DynamoDB
├── outputs.tf           # адреси та паролі
├── Jenkinsfile          # pipeline
├── modules/
│   ├── s3-backend/      # S3-бакет і таблиця DynamoDB для стейту
│   ├── vpc/             # мережа
│   ├── ecr/             # ECR-репозиторій
│   ├── eks/             # кластер, вузли, EBS CSI driver, metrics-server
│   ├── jenkins/         # Jenkins: Helm release, job, доступ Kaniko до ECR
│   └── argo_cd/         # Argo CD: Helm release, Secret застосунку
│       └── charts/      # Helm-чарт з Application і Repository
└── charts/django-app/   # початкова версія чарта для GitOps-репозиторію
```

## Вимоги

Terraform 1.5+, AWS CLI з доступом до акаунта, kubectl.

Потрібен також GitOps-репозиторій із папкою `charts/django-app` у гілці `main` і [fine-grained токен GitHub](https://github.com/settings/personal-access-tokens/new) з доступом лише до нього та правом **Contents: Read and write**.

Для запуску в іншому акаунті змініть ім'я S3-бакета в `main.tf` і `backend.tf`, а також `gitops_repo_url` і `github_username` у `variables.tf`.

Регіон — `eu-north-1`, бо права навчального AWS-акаунта не дозволяють створювати ресурси в `us-west-2`.

## Як застосувати Terraform

Усі команди виконуються з папки `lesson-8-9`.

Задайте токен і свою IP-адресу. Jenkins і Argo CD будуть доступні лише з неї.

```bash
read -rs TF_VAR_github_token && export TF_VAR_github_token
export TF_VAR_allowed_cidrs="[\"$(curl -s https://checkip.amazonaws.com)/32\"]"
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

Створення триває приблизно 20 хвилин. Доступ до кластера:

```bash
aws eks update-kubeconfig --region eu-north-1 --name lesson-8-9-eks
kubectl get pods -A
```

## Як перевірити Jenkins job

```bash
terraform output jenkins_url
terraform output -raw jenkins_admin_password
```

1. Увійдіть як `admin`.
2. Відкрийте job `django-app`. Перша збірка запускається автоматично протягом 2 хвилин. Запустити вручну можна кнопкою **Build Now**.
3. У **Console Output** мають бути рядки `Pushed ...` (образ в ECR) і `main -> main` (новий тег у Git).

Перевірка образу та коміту:

```bash
aws ecr describe-images --region eu-north-1 --repository-name lesson-8-9-ecr --query 'imageDetails[].imageTags'
git ls-remote https://github.com/iDimov/goit-devops-gitops.git main
```

## Як побачити результат в Argo CD

```bash
terraform output argo_cd_url
terraform output -raw argo_cd_admin_password
```

1. Увійдіть як `admin`. Браузер попередить про самопідписаний сертифікат.
2. Застосунок `django-app` має бути у стані **Synced** і **Healthy**. До завершення першої збірки образу ще немає, тому стан буде **Degraded** або **Progressing**.

Те саме в терміналі та адреса застосунку:

```bash
kubectl get applications -n argocd
kubectl get service django-app -n django-app -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}{"\n"}'
```

Щоб перевірити весь процес, змініть заголовок у `django/core/templates/core/index.html`, запуште коміт у `lesson-8-9` і оновіть сторінку застосунку через кілька хвилин.

## Секрети

- Токен GitHub передається через змінну середовища і зберігається в Kubernetes Secret.
- Пароль PostgreSQL і ключ Django генерує Terraform, у Git їх немає.
- Kaniko отримує доступ до ECR через IAM-роль (EKS Pod Identity), без ключів AWS.

Усі ці значення є також у стейті Terraform, тому бакет зашифрований і закритий від публічного доступу.

## Видалення

Спочатку видаліть застосунки, щоб Kubernetes прибрав балансувальники та диски EBS:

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

Кластер, вузли, NAT Gateway і балансувальники оплачуються погодинно, тож видаляйте ресурси одразу після перевірки.
