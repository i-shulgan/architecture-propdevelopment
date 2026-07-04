# Task 5. Управление трафиком внутри кластера Kubernetes

## Состав решения

| Файл | Назначение |
|---|---|
| [deploy-services.sh](deploy-services.sh) | Шаги 1–2: разворачивает четыре сервиса Nginx в одном namespace и назначает метки-роли (`kubectl run ... --labels role=... --expose --port 80`) |
| [non-admin-api-allow.yaml](non-admin-api-allow.yaml) | Сетевые политики пользовательской пары: трафик в обе стороны только между `front-end` и `back-end-api` |
| [admin-api-allow.yaml](admin-api-allow.yaml) | Сетевые политики административной пары: трафик в обе стороны только между `admin-front-end` и `admin-back-end-api` |

## Как работает изоляция

Каждая политика выбирает поды по метке `role` и разрешает входящий трафик (порт 80/TCP) только от парного сервиса. Под, попавший под `podSelector` хотя бы одной политики, по умолчанию закрыт для всего остального входящего трафика — поэтому четыре политики полностью изолируют обе пары: пользовательские сервисы не достучатся до административных, административные — до пользовательских, а любой посторонний под не достучится ни до кого из четырёх.

Требование «в обе стороны» выполняется ingress-правилами на обоих концах пары: каждая сторона принимает соединения от партнёра, ответный трафик установленных соединений разрешён автоматически (stateful).

## Применение

```bash
minikube start --cni=calico       # CNI с поддержкой NetworkPolicy обязателен
./deploy-services.sh
kubectl apply -f non-admin-api-allow.yaml
kubectl apply -f admin-api-allow.yaml
```

> Примечание: на CNI без поддержки NetworkPolicy (дефолтный kindnet в minikube) политики создадутся, но применяться не будут.

## Результаты проверки (Minikube v1.38.1, Kubernetes v1.35.1, Calico)

Проверка тестовыми подами (`kubectl run test-$RANDOM --rm -i --image=alpine [--labels role=...] -- wget -qO- --timeout=2 http://<service>`):

| Откуда (роль пода) | Куда (сервис) | Результат |
|---|---|---|
| front-end | back-end-api-app | ✅ разрешён |
| back-end-api | front-end-app | ✅ разрешён |
| admin-front-end | admin-back-end-api-app | ✅ разрешён |
| admin-back-end-api | admin-front-end-app | ✅ разрешён |
| front-end | admin-back-end-api-app | ⛔ заблокирован |
| admin-front-end | back-end-api-app | ⛔ заблокирован |
| front-end | admin-front-end-app | ⛔ заблокирован |
| без метки | front-end-app | ⛔ заблокирован |
| без метки | back-end-api-app | ⛔ заблокирован |
| без метки | admin-back-end-api-app | ⛔ заблокирован |
