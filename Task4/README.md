# Task 4. Защита доступа к кластеру Kubernetes (RBAC)

## Состав решения

| Файл | Назначение |
|---|---|
| [roles-table.md](roles-table.md) | Заполненная таблица ролей по шаблону курса + обоснование модели |
| [create-users.sh](create-users.sh) | Шаг 3: создание пользователей (клиентские сертификаты через CSR API, группа — в поле `O`) |
| [create-roles.sh](create-roles.sh) | Шаг 4: создание namespace доменов и ролей (ClusterRole / Role) |
| [create-bindings.sh](create-bindings.sh) | Шаг 5: привязка групп пользователей к ролям (ClusterRoleBinding / RoleBinding) |

## Запуск

```bash
minikube start            # пустой кластер (шаг 1)
./create-users.sh         # пользователи и kubeconfig-контексты
./create-roles.sh         # namespace: sales, tenant, finance, data + роли
./create-bindings.sh      # привязки групп к ролям
```

Каталог `certs/` с приватными ключами создаётся скриптом локально и в репозиторий не попадает (в `.gitignore`).

## Созданные пользователи

| Пользователь | Группа | Роль |
|---|---|---|
| `d.ops` | `platform-admins` | cluster-admin (встроенная) |
| `i.sec` | `security-team` | security-auditor (просмотр всего, включая секреты) |
| `o.manager` | `cluster-viewers` | cluster-viewer (только просмотр, без секретов) |
| `s.sre` | `cluster-configurators` | cluster-configurator (настройка кластера) |
| `a.dev` | `sales-developers` | domain-developer в namespace `sales` |

## Результаты проверки (выполнено на Minikube v1.38.1, Kubernetes v1.35.1)

Проверка через реальные контексты пользователей (`kubectl --context=<user>@minikube auth can-i ...`):

| Пользователь | Проверка | Результат |
|---|---|---|
| d.ops | delete deployments -n kube-system | yes ✓ |
| d.ops | list secrets -A | yes ✓ |
| i.sec | list secrets -A | yes ✓ (привилегированный просмотр) |
| i.sec | delete pods -n sales | no ✓ (аудитор не меняет ресурсы) |
| o.manager | list pods -A | yes ✓ |
| o.manager | list secrets -A | no ✓ (секреты закрыты для просмотра) |
| o.manager | create deployments -n sales | no ✓ (только чтение) |
| s.sre | create networkpolicies -n sales | yes ✓ |
| s.sre | create namespaces | yes ✓ |
| s.sre | list secrets -A | no ✓ |
| a.dev | create deployments -n sales | yes ✓ (свой домен) |
| a.dev | create deployments -n tenant | no ✓ (чужой домен закрыт) |
| a.dev | list secrets -n sales | no ✓ |
