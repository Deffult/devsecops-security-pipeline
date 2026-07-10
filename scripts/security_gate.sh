#!/usr/bin/env bash
# =============================================================================
# security_gate.sh
# The final quality/security gate. Aggregates results from all prior scan
# stages (lint, SAST, dependency scan, secret scan, container scan) and
# makes the single pass/fail decision for the pipeline.
#
# Configurable thresholds:
#   MAX_HIGH_SEVERITY  - maximum allowed HIGH severity findings (default: 5)
#   Any CRITICAL finding or detected secret is an automatic hard fail.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"

MAX_HIGH_SEVERITY="${MAX_HIGH_SEVERITY:-5}"

echo "=============================================="
echo " [security_gate.sh] Evaluating Security Gate"
echo " Threshold: MAX_HIGH_SEVERITY=${MAX_HIGH_SEVERITY}"
echo "=============================================="

GATE_FAILED=0
SUMMARY_FILE="${REPORTS_DIR}/security-gate-summary.md"

{
    echo "# Security Gate Summary"
    echo ""
    echo "Generated: $(date -u +'%Y-%m-%dT%H:%M:%SZ')"
    echo ""
    echo "| Check | Result |"
    echo "|-------|--------|"
} > "${SUMMARY_FILE}"

# ---- Helper: count severities across trivy-style JSON reports ----
count_severity() {
    local file="$1"
    local severity="$2"
    if [ ! -f "${file}" ]; then
        echo 0
        return
    fi
    python3 -c "
import json
try:
    with open('${file}') as f:
        data = json.load(f)
    count = 0
    for result in data.get('Results', []) or []:
        for vuln in result.get('Vulnerabilities', []) or []:
            if vuln.get('Severity') == '${severity}':
                count += 1
    print(count)
except Exception:
    print(0)
"
}

# ---- 1. Lint check ----
if [ -s "${REPORTS_DIR}/lint-report.txt" ]; then
    echo "| Lint (Flake8) | ❌ FAILED |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Lint: FAILED (violations present)"
    GATE_FAILED=1
else
    echo "| Lint (Flake8) | ✅ PASSED |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Lint: PASSED"
fi

# ---- 2. Secrets check ----
SECRETS_FOUND=0
if [ -f "${REPORTS_DIR}/secrets-report.json" ]; then
    SECRETS_FOUND=$(python3 -c "
import json
try:
    with open('${REPORTS_DIR}/secrets-report.json') as f:
        data = json.load(f)
    print(len(data) if isinstance(data, list) else 0)
except Exception:
    print(0)
")
fi
if [ "${SECRETS_FOUND}" -gt 0 ]; then
    echo "| Secrets (Gitleaks) | ❌ FAILED (${SECRETS_FOUND} found) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Secrets: FAILED (${SECRETS_FOUND} found)"
    GATE_FAILED=1
else
    echo "| Secrets (Gitleaks) | ✅ PASSED |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Secrets: PASSED"
fi

# ---- 3. SAST (Semgrep) check ----
SAST_HIGH=0
if [ -f "${REPORTS_DIR}/semgrep-report.json" ]; then
    SAST_HIGH=$(python3 -c "
import json
try:
    with open('${REPORTS_DIR}/semgrep-report.json') as f:
        data = json.load(f)
    results = data.get('results', [])
    print(sum(1 for r in results if r.get('extra', {}).get('severity') == 'ERROR'))
except Exception:
    print(0)
")
fi
if [ "${SAST_HIGH}" -gt 0 ]; then
    echo "| SAST (Semgrep) | ❌ FAILED (${SAST_HIGH} high) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] SAST: FAILED (${SAST_HIGH} high severity)"
    GATE_FAILED=1
else
    echo "| SAST (Semgrep) | ✅ PASSED |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] SAST: PASSED"
fi

# ---- 4. Dependency scan (Trivy fs) ----
DEP_CRITICAL=$(count_severity "${REPORTS_DIR}/dependency-scan-report.json" "CRITICAL")
DEP_HIGH=$(count_severity "${REPORTS_DIR}/dependency-scan-report.json" "HIGH")
if [ "${DEP_CRITICAL}" -gt 0 ] || [ "${DEP_HIGH}" -gt "${MAX_HIGH_SEVERITY}" ]; then
    echo "| Dependency Scan | ❌ FAILED (Critical: ${DEP_CRITICAL}, High: ${DEP_HIGH}) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Dependency Scan: FAILED (Critical: ${DEP_CRITICAL}, High: ${DEP_HIGH})"
    GATE_FAILED=1
else
    echo "| Dependency Scan | ✅ PASSED (Critical: ${DEP_CRITICAL}, High: ${DEP_HIGH}) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Dependency Scan: PASSED (Critical: ${DEP_CRITICAL}, High: ${DEP_HIGH})"
fi

# ---- 5. Container image scan (Trivy image) ----
IMG_CRITICAL=$(count_severity "${REPORTS_DIR}/container-scan-report.json" "CRITICAL")
IMG_HIGH=$(count_severity "${REPORTS_DIR}/container-scan-report.json" "HIGH")
if [ "${IMG_CRITICAL}" -gt 0 ] || [ "${IMG_HIGH}" -gt "${MAX_HIGH_SEVERITY}" ]; then
    echo "| Container Scan | ❌ FAILED (Critical: ${IMG_CRITICAL}, High: ${IMG_HIGH}) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Container Scan: FAILED (Critical: ${IMG_CRITICAL}, High: ${IMG_HIGH})"
    GATE_FAILED=1
else
    echo "| Container Scan | ✅ PASSED (Critical: ${IMG_CRITICAL}, High: ${IMG_HIGH}) |" >> "${SUMMARY_FILE}"
    echo "[security_gate.sh] Container Scan: PASSED (Critical: ${IMG_CRITICAL}, High: ${IMG_HIGH})"
fi

echo "" >> "${SUMMARY_FILE}"
if [ "${GATE_FAILED}" -eq 1 ]; then
    echo "## Result: ❌ GATE FAILED — merge/deploy blocked." >> "${SUMMARY_FILE}"
else
    echo "## Result: ✅ GATE PASSED — safe to proceed." >> "${SUMMARY_FILE}"
fi

echo "=============================================="
cat "${SUMMARY_FILE}"
echo "=============================================="

if [ "${GATE_FAILED}" -eq 1 ]; then
    echo "[security_gate.sh] FINAL RESULT: GATE FAILED"
    exit 1
fi

echo "[security_gate.sh] FINAL RESULT: GATE PASSED"
exit 0
