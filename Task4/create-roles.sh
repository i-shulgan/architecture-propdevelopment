#!/usr/bin/env bash
# Task 4, шаг 4. Создание ролей (соответствуют таблице roles-table.md).
#
# Создаёт:
#   - namespace для каждого бизнес-домена PropDevelopment;
#   - ClusterRole security-auditor  — привилегированный просмотр всего, включая секреты;
#   - ClusterRole cluster-viewer    — просмотр ресурсов кластера без секретов;
#   - ClusterRole cluster-configurator — настройка кластера без секретов и RBAC;
#   - Role domain-developer         — управление рабочими нагрузками в namespace домена.
# Роль полного администратора отдельно не создаётся — используется встроенная
# ClusterRole cluster-admin.
set -euo pipefail

DOMAIN_NAMESPACES=(sales tenant finance data)

echo "==> Создаю namespace бизнес-доменов"
for ns in "${DOMAIN_NAMESPACES[@]}"; do
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
done

echo "==> Создаю кластерные роли"
kubectl apply -f - <<'EOF'
# Привилегированная роль: просмотр всех ресурсов, включая секреты (для аудита ИБ)
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: security-auditor
rules:
  - apiGroups: ["*"]
    resources: ["*"]
    verbs: ["get", "list", "watch"]
---
# Только просмотр ресурсов кластера, секреты исключены
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-viewer
rules:
  - apiGroups: [""]
    resources:
      - pods
      - pods/log
      - services
      - endpoints
      - configmaps
      - namespaces
      - nodes
      - events
      - persistentvolumes
      - persistentvolumeclaims
      - resourcequotas
      - limitranges
      - serviceaccounts
    verbs: ["get", "list", "watch"]
  - apiGroups: ["apps"]
    resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["batch"]
    resources: ["jobs", "cronjobs"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["networking.k8s.io"]
    resources: ["ingresses", "networkpolicies"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["metrics.k8s.io"]
    resources: ["pods", "nodes"]
    verbs: ["get", "list"]
---
# Настройка кластера: namespace, квоты, сетевые политики, хранение, узлы.
# Без секретов и без управления RBAC.
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-configurator
rules:
  - apiGroups: [""]
    resources: ["namespaces", "resourcequotas", "limitranges"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: [""]
    resources: ["nodes"]
    verbs: ["get", "list", "watch", "update", "patch"]
  - apiGroups: [""]
    resources: ["persistentvolumes"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["networking.k8s.io"]
    resources: ["networkpolicies", "ingressclasses"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["storage.k8s.io"]
    resources: ["storageclasses"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["scheduling.k8s.io"]
    resources: ["priorityclasses"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: [""]
    resources: ["pods", "services", "events", "configmaps"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["apps"]
    resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
    verbs: ["get", "list", "watch"]
EOF

echo "==> Создаю роль разработчика в namespace каждого домена"
for ns in "${DOMAIN_NAMESPACES[@]}"; do
  kubectl apply -f - <<EOF
# Управление рабочими нагрузками строго внутри namespace домена.
# Секреты не входят: их доставляет CI/CD платформенной команды.
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: domain-developer
  namespace: ${ns}
rules:
  - apiGroups: [""]
    resources:
      - pods
      - pods/log
      - pods/exec
      - pods/portforward
      - services
      - configmaps
      - persistentvolumeclaims
      - events
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["apps"]
    resources: ["deployments", "replicasets", "statefulsets", "daemonsets"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["batch"]
    resources: ["jobs", "cronjobs"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["networking.k8s.io"]
    resources: ["ingresses"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF
done

echo
echo "Готово. Проверка: kubectl get clusterroles security-auditor cluster-viewer cluster-configurator"
