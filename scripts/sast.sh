#!/usr/bin/env bash
# =============================================================================
# sast.sh
# Runs Semgrep static application security testing against the codebase
# using the ruleset defined in configs/semgrep.yml, producing both a
# human-readable and a SARIF (machine-readable) report.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"
CONFIG_FILE="${PROJECT_ROOT}/configs/semgrep.yml"

mkdir -p "${REPORTS_DIR}"

echo "=============================================="
echo " [sast.sh] Running Semgrep SAST scan"
echo "=============================================="

if ! command -v semgrep >/dev/null 2>&1; then
    echo "[sast.sh] semgrep not found, installing..."
    pip install --quiet semgrep
fi

set +e
semgrep scan \
    --config "${CONFIG_FILE}" \
    --config "p/security-audit" \
    --config "p/python" \
    --sarif --output "${REPORTS_DIR}/semgrep-report.sarif" \
    --json --output "${REPORTS_DIR}/semgrep-report.json" \
    --error \
    "${PROJECT_ROOT}/sample-app"
SEMGREP_EXIT_CODE=$?
set -e

echo "[sast.sh] Reports written to:"
echo "  - ${REPORTS_DIR}/semgrep-report.sarif"
echo "  - ${REPORTS_DIR}/semgrep-report.json"

# Count findings by severity using python for portable JSON parsing.
CRITICAL_COUNT=$(python3 -c "
import json, sys
try:
    with open('${REPORTS_DIR}/semgrep-report.json') as f:
        data = json.load(f)
    results = data.get('results', [])
    high = sum(1 for r in results if r.get('extra', {}).get('severity') == 'ERROR')
    print(high)
except Exception:
    print(0)
")

echo "[sast.sh] High/Error severity findings: ${CRITICAL_COUNT}"

if [ "${SEMGREP_EXIT_CODE}" -ne 0 ] && [ "${SEMGREP_EXIT_CODE}" -ne 1 ]; then
    echo "[sast.sh] FAILED: Semgrep encountered an execution error."
    exit 1
fi

if [ "${CRITICAL_COUNT}" -gt 0 ]; then
    echo "[sast.sh] FAILED: Semgrep found ${CRITICAL_COUNT} high-severity issue(s)."
    exit 1
fi

echo "[sast.sh] PASSED: No high-severity SAST findings."
exit 0
