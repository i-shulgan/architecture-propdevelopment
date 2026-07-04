#!/usr/bin/env bash
# Task 4, шаг 3. Создание пользователей кластера Kubernetes.
#
# Для каждого пользователя:
#   1) генерируется закрытый ключ и CSR (группа пользователя кладётся в поле O субъекта);
#   2) CSR подписывается CA кластера через API CertificateSigningRequest;
#   3) пользователь и контекст добавляются в kubeconfig.
#
# Использование: ./create-users.sh
set -euo pipefail

# Пользователи в формате "имя:группа" (группа попадает в поле O сертификата
# и используется в привязках из create-bindings.sh)
USERS=(
  "d.ops:platform-admins"
  "i.sec:security-team"
  "o.manager:cluster-viewers"
  "s.sre:cluster-configurators"
  "a.dev:sales-developers"
)

CERT_DIR="${CERT_DIR:-$(dirname "$0")/certs}"
CERT_TTL_SECONDS=$((90 * 24 * 3600))   # срок жизни сертификата — 90 дней
CLUSTER_NAME="$(kubectl config view --minify -o jsonpath='{.clusters[0].name}')"

mkdir -p "$CERT_DIR"

for entry in "${USERS[@]}"; do
  user="${entry%%:*}"
  group="${entry##*:}"
  key="$CERT_DIR/$user.key"
  csr="$CERT_DIR/$user.csr"
  crt="$CERT_DIR/$user.crt"

  echo "==> Создаю пользователя '$user' (группа '$group')"

  openssl genrsa -out "$key" 2048 2>/dev/null
  openssl req -new -key "$key" -out "$csr" -subj "/CN=${user}/O=${group}"

  csr_b64="$(base64 < "$csr" | tr -d '\n')"

  kubectl delete csr "$user" --ignore-not-found >/dev/null
  kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ${user}
spec:
  request: ${csr_b64}
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: ${CERT_TTL_SECONDS}
  usages: ["client auth"]
EOF

  kubectl certificate approve "$user"

  # ждём, пока контроллер подпишет сертификат
  cert_data=""
  for _ in $(seq 1 15); do
    cert_data="$(kubectl get csr "$user" -o jsonpath='{.status.certificate}')"
    [ -n "$cert_data" ] && break
    sleep 1
  done
  if [ -z "$cert_data" ]; then
    echo "ОШИБКА: сертификат для '$user' не был подписан" >&2
    exit 1
  fi
  printf '%s' "$cert_data" | base64 -d > "$crt"

  kubectl config set-credentials "$user" \
    --client-key="$key" \
    --client-certificate="$crt" \
    --embed-certs=true
  kubectl config set-context "${user}@${CLUSTER_NAME}" \
    --cluster="$CLUSTER_NAME" \
    --user="$user"

  echo "    контекст: ${user}@${CLUSTER_NAME}"
done

echo
echo "Готово. Проверка: kubectl --context=<user>@${CLUSTER_NAME} auth whoami"
