#!/usr/bin/env bash
# =============================================================================
# lint.sh
# Runs static code style/quality checks (Flake8) against the sample app.
# Exits non-zero on any violation so CI fails fast on low-quality code.
# =============================================================================

set -euo pipefail

# Resolve project root regardless of where the script is invoked from.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPORTS_DIR="${PROJECT_ROOT}/reports"
TARGET_DIR="${PROJECT_ROOT}/sample-app"

mkdir -p "${REPORTS_DIR}"

echo "=============================================="
echo " [lint.sh] Running Flake8 static lint checks"
echo "=============================================="

# Ensure flake8 is available; install if missing (useful for local runs).
if ! command -v flake8 >/dev/null 2>&1; then
    echo "[lint.sh] flake8 not found, installing..."
    pip install --quiet flake8
fi

# Run flake8 with sane defaults:
#   --max-line-length=100  -> modern, readable line length
#   --output-file           -> persist results for CI artifact upload
set +e
flake8 "${TARGET_DIR}" \
    --max-line-length=100 \
    --exclude=".git,__pycache__,venv,.venv" \
    --format=default \
    --output-file="${REPORTS_DIR}/lint-report.txt"
LINT_EXIT_CODE=$?
set -e

# Always print the report to stdout for quick visibility in CI logs.
if [ -s "${REPORTS_DIR}/lint-report.txt" ]; then
    echo "[lint.sh] Lint findings:"
    cat "${REPORTS_DIR}/lint-report.txt"
else
    echo "[lint.sh] No lint findings. Report file created (empty) at ${REPORTS_DIR}/lint-report.txt"
fi

if [ "${LINT_EXIT_CODE}" -ne 0 ]; then
    echo "[lint.sh] FAILED: Lint violations detected."
    exit 1
fi

echo "[lint.sh] PASSED: No lint violations."
exit 0
