#!/usr/bin/env bash
# =============================================================================
# secrets.sh
# Scans the entire repository history/working tree for hardcoded secrets
# (API keys, tokens, passwords, private keys) using Gitleaks.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"
GITLEAKS_CONFIG="${PROJECT_ROOT}/configs/gitleaks.toml"

mkdir -p "${REPORTS_DIR}"

echo "=============================================="
echo " [secrets.sh] Running Gitleaks secret detection"
echo "=============================================="

if ! command -v gitleaks >/dev/null 2>&1; then
    echo "[secrets.sh] gitleaks not found. Install: https://github.com/gitleaks/gitleaks#installing"
    exit 1
fi

set +e
gitleaks detect \
    --source "${PROJECT_ROOT}" \
    --config "${GITLEAKS_CONFIG}" \
    --report-format json \
    --report-path "${REPORTS_DIR}/secrets-report.json" \
    --no-git \
    --verbose
GITLEAKS_EXIT_CODE=$?
set -e

echo "[secrets.sh] Report written to: ${REPORTS_DIR}/secrets-report.json"

# Gitleaks exit code 1 means leaks were found; 0 means clean.
if [ "${GITLEAKS_EXIT_CODE}" -eq 1 ]; then
    echo "[secrets.sh] FAILED: Secrets detected in repository."
    exit 1
elif [ "${GITLEAKS_EXIT_CODE}" -gt 1 ]; then
    echo "[secrets.sh] FAILED: Gitleaks encountered an execution error."
    exit 1
fi

echo "[secrets.sh] PASSED: No secrets detected."
exit 0
