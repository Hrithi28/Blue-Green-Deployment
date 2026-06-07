#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# switch-traffic.sh  –  Manually switch live traffic between Blue and Green
# Usage:
#   ./scripts/switch-traffic.sh blue
#   ./scripts/switch-traffic.sh green
#   ./scripts/switch-traffic.sh status
# ─────────────────────────────────────────────────────────────────────────────

set -euo pipefail

NAMESPACE="blue-green"
SERVICE="webapp-service"
APP="webapp"

RED='\033[0;31m'; GREEN='\033[0;32m'; BLUE='\033[0;34m'
YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'

usage() {
    echo -e "${CYAN}Usage: $0 <blue|green|status|rollback>${NC}"
    exit 1
}

get_active() {
    kubectl get svc "${SERVICE}" -n "${NAMESPACE}" \
        -o jsonpath='{.spec.selector.version}' 2>/dev/null || echo "unknown"
}

status() {
    local active
    active=$(get_active)
    echo -e "\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}  Blue-Green Traffic Status${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "  Namespace : ${NAMESPACE}"
    echo -e "  Service   : ${SERVICE}"
    echo -e "  Active    : $([ "$active" = "blue" ] && echo "${BLUE}● BLUE${NC}" || echo "${GREEN}● GREEN${NC}")"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"

    echo -e "${YELLOW}Blue pods:${NC}"
    kubectl get pods -n "${NAMESPACE}" -l app="${APP}",version=blue \
        -o wide --no-headers 2>/dev/null || echo "  (none)"

    echo -e "\n${YELLOW}Green pods:${NC}"
    kubectl get pods -n "${NAMESPACE}" -l app="${APP}",version=green \
        -o wide --no-headers 2>/dev/null || echo "  (none)"
}

switch_to() {
    local target="$1"
    local current
    current=$(get_active)

    if [[ "$target" != "blue" && "$target" != "green" ]]; then
        echo -e "${RED}Error: target must be 'blue' or 'green'${NC}" >&2
        exit 1
    fi

    if [[ "$current" == "$target" ]]; then
        echo -e "${YELLOW}Traffic is already routing to [${target}]. No change made.${NC}"
        exit 0
    fi

    echo -e "\n🔀 Switching traffic: ${YELLOW}[${current}]${NC} → ${CYAN}[${target}]${NC}"

    kubectl patch svc "${SERVICE}" -n "${NAMESPACE}" \
        -p "{\"spec\":{\"selector\":{\"app\":\"${APP}\",\"version\":\"${target}\"}}}"

    # Verify
    local verified
    verified=$(get_active)
    if [[ "$verified" == "$target" ]]; then
        echo -e "\n${GREEN}✅ Traffic successfully switched to [${target}]${NC}\n"
    else
        echo -e "\n${RED}❌ Switch failed! Active is still: ${verified}${NC}" >&2
        exit 1
    fi
}

rollback() {
    local current
    current=$(get_active)
    local target
    target=$( [ "$current" = "blue" ] && echo "green" || echo "blue" )
    echo -e "${YELLOW}⚠  Rollback: reverting from [${current}] → [${target}]${NC}"
    switch_to "${target}"
}

# ─── Main ─────────────────────────────────────────────────────────────────────
[[ $# -lt 1 ]] && usage

case "$1" in
    blue|green)  switch_to "$1" ;;
    status)      status ;;
    rollback)    rollback ;;
    *)           usage ;;
esac
