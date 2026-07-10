#!/usr/bin/env bash
# =============================================================================
# deploy.sh
# Builds and (re)deploys the sample application via Docker Compose.
# Only intended to run AFTER the security gate has passed.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
COMPOSE_FILE="${PROJECT_ROOT}/docker/docker-compose.yml"

echo "=============================================="
echo " [deploy.sh] Deploying via Docker Compose"
echo "=============================================="

if ! command -v docker >/dev/null 2>&1; then
    echo "[deploy.sh] Docker is not installed. Aborting."
    exit 1
fi

# Prefer the modern 'docker compose' plugin, fall back to legacy binary.
COMPOSE_CMD="docker compose"
if ! docker compose version >/dev/null 2>&1; then
    COMPOSE_CMD="docker-compose"
fi

echo "[deploy.sh] Using: ${COMPOSE_CMD}"
echo "[deploy.sh] Pulling/building latest images..."
${COMPOSE_CMD} -f "${COMPOSE_FILE}" build --pull

echo "[deploy.sh] Starting services (detached)..."
${COMPOSE_CMD} -f "${COMPOSE_FILE}" up -d

echo "[deploy.sh] Waiting for health check..."
ATTEMPTS=0
MAX_ATTEMPTS=15
until curl -sf http://localhost:5000/health >/dev/null 2>&1; do
    ATTEMPTS=$((ATTEMPTS + 1))
    if [ "${ATTEMPTS}" -ge "${MAX_ATTEMPTS}" ]; then
        echo "[deploy.sh] FAILED: Service did not become healthy in time."
        ${COMPOSE_CMD} -f "${COMPOSE_FILE}" logs --tail=50
        exit 1
    fi
    sleep 2
done

echo "[deploy.sh] SUCCESS: Service is healthy and running at http://localhost:5000"
exit 0
