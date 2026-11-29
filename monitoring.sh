#!/usr/bin/env bash
#
# Start, stop and check the monitoring stack.
#
# Usage: ./monitoring.sh {start|stop|restart|status|version}
#
# Data (metrics, logs, Grafana settings) is kept in Docker volumes and is
# never deleted by this script.

set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"

STARTUP_TIMEOUT=${STARTUP_TIMEOUT:-120}   # Seconds to wait for services to become healthy

# name | health URL | URL shown to the user
SERVICES=(
  "Grafana|http://localhost:3000/api/health|http://localhost:3000"
  "Prometheus|http://localhost:9090/-/healthy|http://localhost:9090"
  "Loki|http://localhost:3100/ready|http://localhost:3100"
  "Alloy|http://localhost:12345/-/ready|http://localhost:12345"
  "Node Exporter|http://localhost:9100/metrics|http://localhost:9100/metrics"
)

if [[ -t 1 ]]; then
  GREEN=$'\e[32m' RED=$'\e[31m' YELLOW=$'\e[33m' BOLD=$'\e[1m' RESET=$'\e[0m'
else
  GREEN='' RED='' YELLOW='' BOLD='' RESET=''
fi

info()  { echo "${BOLD}==>${RESET} $*"; }
fail()  { echo "${RED}Error:${RESET} $*" >&2; exit 1; }

usage() {
  cat <<EOF
Usage: ./monitoring.sh <command>

Commands:
  start     Start all services and wait until they are healthy
  stop      Stop all services (data is kept)
  restart   Stop, then start
  status    Show container state and health of each service
  version   Show the version of this stack

Environment:
  STARTUP_TIMEOUT   Seconds 'start' waits for services (default: 120)
EOF
}

check_requirements() {
  command -v docker >/dev/null 2>&1 || fail "docker is not installed."
  docker compose version >/dev/null 2>&1 || fail "the Docker Compose plugin is not installed."
  docker info >/dev/null 2>&1 || fail "cannot reach the Docker daemon. Is it running, and can you use it without sudo?"
  command -v curl >/dev/null 2>&1 || fail "curl is not installed."
}

is_healthy() {
  curl -fsS -o /dev/null --max-time 3 "$1" 2>/dev/null
}

# Prints one line per service. Returns 0 only if every service is healthy.
print_health() {
  local all_ok=0 name health_url open_url
  for entry in "${SERVICES[@]}"; do
    IFS='|' read -r name health_url open_url <<<"$entry"
    if is_healthy "$health_url"; then
      printf "  ${GREEN}✔${RESET} %-14s %s\n" "$name" "$open_url"
    else
      printf "  ${RED}✘${RESET} %-14s %s\n" "$name" "$open_url"
      all_ok=1
    fi
  done
  return $all_ok
}

wait_until_healthy() {
  local deadline=$((SECONDS + STARTUP_TIMEOUT)) pending name health_url open_url
  info "Waiting for services to become healthy (up to ${STARTUP_TIMEOUT}s)..."
  while (( SECONDS < deadline )); do
    pending=()
    for entry in "${SERVICES[@]}"; do
      IFS='|' read -r name health_url open_url <<<"$entry"
      is_healthy "$health_url" || pending+=("$name")
    done
    (( ${#pending[@]} == 0 )) && return 0
    sleep 3
  done
  echo "${YELLOW}Still not healthy after ${STARTUP_TIMEOUT}s:${RESET} ${pending[*]}" >&2
  return 1
}

cmd_start() {
  check_requirements
  info "Starting the monitoring stack..."
  docker compose up -d
  echo
  if wait_until_healthy; then
    echo
    info "${GREEN}All services are up.${RESET}"
    print_health || true
    echo
    echo "  Grafana login: as set in .env (default admin / admin)"
  else
    echo
    print_health || true
    echo
    fail "some services did not become healthy. Check them with: docker compose logs <service>"
  fi
}

cmd_stop() {
  check_requirements
  info "Stopping the monitoring stack..."
  docker compose stop
  echo
  info "${GREEN}All services stopped.${RESET} Data is kept. Start again with: ./monitoring.sh start"
}

cmd_status() {
  check_requirements
  info "Containers"
  docker compose ps -a --format 'table {{.Name}}\t{{.Status}}'
  echo
  info "Health"
  if print_health; then
    echo
    info "${GREEN}All services healthy.${RESET}"
  else
    echo
    info "${YELLOW}Some services are down or not ready.${RESET}"
    return 1
  fi
}

case "${1:-}" in
  start)   cmd_start ;;
  stop)    cmd_stop ;;
  restart) cmd_stop; echo; cmd_start ;;
  status)  cmd_status ;;
  version|-v|--version) echo "monitoring-infrastructure $(cat VERSION 2>/dev/null || echo unknown)" ;;
  -h|--help|help) usage ;;
  "")      usage; exit 1 ;;
  *)       echo "Unknown command: $1" >&2; echo; usage; exit 1 ;;
esac
