#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OVERALL_FAIL=0

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

echo "========================================"
echo "  claude-watchdog tests"
echo "========================================"

for test_file in "$SCRIPT_DIR"/test-watch-*.sh "$SCRIPT_DIR"/test-all-watches.sh "$SCRIPT_DIR"/test-engine.sh "$SCRIPT_DIR"/test-output.sh "$SCRIPT_DIR"/test-logging.sh "$SCRIPT_DIR"/test-analyze.sh "$SCRIPT_DIR"/test-reset-decisions.sh "$SCRIPT_DIR"/test-ambient.sh "$SCRIPT_DIR"/test-deprecation.sh "$SCRIPT_DIR"/test-hooks.sh "$SCRIPT_DIR"/test-permission-modes.sh "$SCRIPT_DIR"/test-predicate-is-recoverable.sh "$SCRIPT_DIR"/test-unattended.sh "$SCRIPT_DIR"/test-overrides.sh; do
  echo ""
  if bash "$test_file"; then
    :
  else
    OVERALL_FAIL=1
  fi
done

echo ""
if [ "$OVERALL_FAIL" -gt 0 ]; then
  echo -e "${RED}Some test suites failed.${NC}"
  exit 1
else
  echo -e "${GREEN}All test suites passed.${NC}"
fi
