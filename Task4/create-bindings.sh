#!/usr/bin/env bash
# Task 4, шаг 5. Связывание пользователей (групп) с ролями.
#
# Привязки выдаются группам, а не отдельным пользователям: группа пользователя
# берётся из поля O его клиентского сертификата (см. create-users.sh), поэтому
# добавление нового сотрудника в группу не требует изменения RBAC-объектов.
set -euo pipefail

echo "==> Кластерные привязки"
kubectl apply -f - <<'EOF'
# Полный доступ — DevOps-инженеры платформенной команды
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: platform-admins-cluster-admin
subjects:
  - kind: Group
    name: platform-admins
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
---
# Привилегированный просмотр (включая секреты) — специалист по ИБ
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: security-team-auditor
subjects:
  - kind: Group
    name: security-team
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: security-auditor
  apiGroup: rbac.authorization.k8s.io
---
# Только просмотр — менеджеры операционных команд, владельцы продуктов, аналитики
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: cluster-viewers-view
subjects:
  - kind: Group
    name: cluster-viewers
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: cluster-viewer
  apiGroup: rbac.authorization.k8s.io
---
# Настройка кластера — инженеры по эксплуатации
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: cluster-configurators-configure
subjects:
  - kind: Group
    name: cluster-configurators
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: cluster-configurator
  apiGroup: rbac.authorization.k8s.io
EOF

echo "==> Привязки разработчиков к namespace своих доменов"
for ns in sales tenant finance data; do
  kubectl apply -f - <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: ${ns}-developers-edit
  namespace: ${ns}
subjects:
  - kind: Group
    name: ${ns}-developers
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: domain-developer
  apiGroup: rbac.authorization.k8s.io
EOF
done

echo
echo "Готово. Примеры проверки:"
echo "  kubectl auth can-i list secrets -A --as=i.sec --as-group=security-team          # yes"
echo "  kubectl auth can-i list secrets -A --as=o.manager --as-group=cluster-viewers    # no"
echo "  kubectl auth can-i list pods -A --as=o.manager --as-group=cluster-viewers       # yes"
echo "  kubectl auth can-i create networkpolicies --as=s.sre --as-group=cluster-configurators  # yes"
echo "  kubectl auth can-i create deployments -n sales  --as=a.dev --as-group=sales-developers # yes"
echo "  kubectl auth can-i create deployments -n tenant --as=a.dev --as-group=sales-developers # no"
