#!/usr/bin/env bash
# =============================================================================
# container_scan.sh
# Builds the sample-app Docker image and scans it with Trivy for OS-level
# and application-level vulnerabilities plus Dockerfile misconfigurations.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"
TRIVY_CONFIG="${PROJECT_ROOT}/configs/trivy.yaml"
IMAGE_NAME="devsecops-sample-app:scan"

mkdir -p "${REPORTS_DIR}"

echo "=============================================="
echo " [container_scan.sh] Building image for scan"
echo "=============================================="

docker build -t "${IMAGE_NAME}" "${PROJECT_ROOT}/sample-app"

echo "=============================================="
echo " [container_scan.sh] Running Trivy image scan"
echo "=============================================="

if ! command -v trivy >/dev/null 2>&1; then
    echo "[container_scan.sh] trivy not found. Install: https://aquasecurity.github.io/trivy/"
    exit 1
fi

set +e
trivy image \
    --config "${TRIVY_CONFIG}" \
    --format json --output "${REPORTS_DIR}/container-scan-report.json" \
    "${IMAGE_NAME}"
TRIVY_EXIT=$?

trivy image \
    --config "${TRIVY_CONFIG}" \
    --format table --output "${REPORTS_DIR}/container-scan-report.txt" \
    "${IMAGE_NAME}"

# Dockerfile misconfiguration scan (CIS-style checks).
trivy config \
    --format json --output "${REPORTS_DIR}/dockerfile-config-report.json" \
    "${PROJECT_ROOT}/sample-app/Dockerfile"
set -e

echo "[container_scan.sh] Reports written to:"
echo "  - ${REPORTS_DIR}/container-scan-report.json"
echo "  - ${REPORTS_DIR}/container-scan-report.txt"
echo "  - ${REPORTS_DIR}/dockerfile-config-report.json"

CRITICAL_COUNT=$(python3 -c "
import json
try:
    with open('${REPORTS_DIR}/container-scan-report.json') as f:
        data = json.load(f)
    count = 0
    for result in data.get('Results', []) or []:
        for vuln in result.get('Vulnerabilities', []) or []:
            if vuln.get('Severity') == 'CRITICAL':
                count += 1
    print(count)
except Exception:
    print(0)
")

echo "[container_scan.sh] CRITICAL image vulnerabilities: ${CRITICAL_COUNT}"

if [ "${TRIVY_EXIT}" -ne 0 ]; then
    echo "[container_scan.sh] FAILED: Trivy image scan execution error."
    exit 1
fi

if [ "${CRITICAL_COUNT}" -gt 0 ]; then
    echo "[container_scan.sh] FAILED: ${CRITICAL_COUNT} CRITICAL image vulnerabilities found."
    exit 1
fi

echo "[container_scan.sh] PASSED: No CRITICAL image vulnerabilities."
exit 0
