#!/usr/bin/env bash
# =============================================================================
# dependency_scan.sh
# Scans Python dependencies (requirements.txt) for known vulnerabilities
# using Trivy's filesystem scan mode. Produces JSON + table reports.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"
TARGET_DIR="${PROJECT_ROOT}/sample-app"
TRIVY_CONFIG="${PROJECT_ROOT}/configs/trivy.yaml"

mkdir -p "${REPORTS_DIR}"

echo "=============================================="
echo " [dependency_scan.sh] Running Trivy dependency scan"
echo "=============================================="

if ! command -v trivy >/dev/null 2>&1; then
    echo "[dependency_scan.sh] trivy not found. Install: https://aquasecurity.github.io/trivy/"
    echo "[dependency_scan.sh] Attempting install via official script (Linux only)..."
    curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | \
        sh -s -- -b /usr/local/bin
fi

set +e
trivy fs \
    --config "${TRIVY_CONFIG}" \
    --scanners vuln \
    --format json --output "${REPORTS_DIR}/dependency-scan-report.json" \
    "${TARGET_DIR}"
TRIVY_JSON_EXIT=$?

trivy fs \
    --config "${TRIVY_CONFIG}" \
    --scanners vuln \
    --format table --output "${REPORTS_DIR}/dependency-scan-report.txt" \
    "${TARGET_DIR}"
set -e

echo "[dependency_scan.sh] Reports written to:"
echo "  - ${REPORTS_DIR}/dependency-scan-report.json"
echo "  - ${REPORTS_DIR}/dependency-scan-report.txt"

# Extract CRITICAL and HIGH counts for the security gate to consume.
CRITICAL_COUNT=$(python3 -c "
import json
try:
    with open('${REPORTS_DIR}/dependency-scan-report.json') as f:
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

echo "[dependency_scan.sh] CRITICAL vulnerabilities found: ${CRITICAL_COUNT}"

if [ "${TRIVY_JSON_EXIT}" -ne 0 ]; then
    echo "[dependency_scan.sh] FAILED: Trivy scan execution error."
    exit 1
fi

if [ "${CRITICAL_COUNT}" -gt 0 ]; then
    echo "[dependency_scan.sh] FAILED: ${CRITICAL_COUNT} CRITICAL dependency vulnerabilities found."
    exit 1
fi

echo "[dependency_scan.sh] PASSED: No CRITICAL dependency vulnerabilities."
exit 0
