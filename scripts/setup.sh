#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# setup.sh  –  Bootstrap Blue-Green environment on local Minikube / K3s
# Run once to create namespace, deploy both slots, and set up the service.
# ─────────────────────────────────────────────────────────────────────────────

set -euo pipefail

NAMESPACE="blue-green"
K8S_DIR="$(dirname "$0")/../k8s"

GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'; NC='\033[0m'

step() { echo -e "\n${CYAN}▶ $1${NC}"; }
ok()   { echo -e "${GREEN}  ✓ $1${NC}"; }
warn() { echo -e "${YELLOW}  ⚠ $1${NC}"; }

# ── Preflight ─────────────────────────────────────────────────────────────────
step "Checking prerequisites..."
for cmd in kubectl docker; do
    command -v "$cmd" >/dev/null 2>&1 && ok "$cmd found" || { echo "❌ $cmd not found"; exit 1; }
done

# ── Namespace ─────────────────────────────────────────────────────────────────
step "Creating namespace [${NAMESPACE}]..."
kubectl apply -f "${K8S_DIR}/service.yaml"
ok "Namespace ready"

# ── Deployments ───────────────────────────────────────────────────────────────
step "Deploying BLUE slot (v1)..."
kubectl apply -f "${K8S_DIR}/blue-deployment.yaml"

step "Deploying GREEN slot (v2)..."
kubectl apply -f "${K8S_DIR}/green-deployment.yaml"

# ── Wait for readiness ────────────────────────────────────────────────────────
step "Waiting for Blue deployment to be ready..."
kubectl rollout status deployment/blue-deployment -n "${NAMESPACE}" --timeout=120s
ok "Blue deployment ready"

step "Waiting for Green deployment to be ready..."
kubectl rollout status deployment/green-deployment -n "${NAMESPACE}" --timeout=120s
ok "Green deployment ready"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  ✅  Blue-Green environment is ready!${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "  Pods:"
kubectl get pods -n "${NAMESPACE}" -o wide
echo ""
echo "  Service:"
kubectl get svc -n "${NAMESPACE}"
echo ""
echo "  Minikube access:"
echo "    minikube service webapp-service -n ${NAMESPACE} --url"
echo ""
echo "  Switch traffic:"
echo "    ./scripts/switch-traffic.sh green   # promote green"
echo "    ./scripts/switch-traffic.sh blue    # rollback to blue"
echo "    ./scripts/switch-traffic.sh status  # check active slot"
echo ""
