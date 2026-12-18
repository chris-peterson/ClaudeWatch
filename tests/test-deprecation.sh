#!/bin/bash
# Tests for the SessionStart switch-over notice (scripts/deprecation.py, [HK-07]).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
NOTICE="$PLUGIN_ROOT/scripts/deprecation.py"

PASS=0
FAIL=0
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# An installed copy lives at <config>/plugins/cache/<marketplace>/<plugin>/<version>.
INSTALLED="$TMP/config/plugins/cache/acme-market/ClaudeWatch/1.0.2"
mkdir -p "$INSTALLED"

run() {  # run <plugin-root> <config-dir> → stdout
  CLAUDE_PLUGIN_ROOT="$1" CLAUDE_CONFIG_DIR="$2" python3 "$NOTICE"
}

field() {  # field <json> <python expression over d>
  printf '%s' "$1" | python3 -c "import json,sys; d=json.load(sys.stdin); print($2)"
}

check() {
  local label="$1" haystack="$2" needle="$3"
  if printf '%s' "$haystack" | grep -qF -- "$needle"; then
    PASS=$((PASS + 1)); echo -e "  ${GREEN}PASS${NC}: $label"
  else
    FAIL=$((FAIL + 1)); echo -e "  ${RED}FAIL${NC}: $label (missing: $needle)"
  fi
}

check_absent() {
  local label="$1" haystack="$2" needle="$3"
  if printf '%s' "$haystack" | grep -qF -- "$needle"; then
    FAIL=$((FAIL + 1)); echo -e "  ${RED}FAIL${NC}: $label (unexpected: $needle)"
  else
    PASS=$((PASS + 1)); echo -e "  ${GREEN}PASS${NC}: $label"
  fi
}

echo "Running switch-over notice tests..."

echo "--- lookout not installed ---"
out=$(run "$INSTALLED" "$TMP/config")
user=$(field "$out" 'd["systemMessage"]')
agent=$(field "$out" 'd["hookSpecificOutput"]["additionalContext"]')
event=$(field "$out" 'd["hookSpecificOutput"]["hookEventName"]')
check "names the SessionStart event" "$event" "SessionStart"
check "tells the user it is replaced" "$user" "ClaudeWatch is replaced by lookout"
check "installs lookout from the same marketplace" "$user" "claude plugin install lookout@acme-market"
check "uninstalls ClaudeWatch from the same marketplace" "$user" "claude plugin uninstall ClaudeWatch@acme-market"
check "says the overrides carry over" "$user" "copies your ClaudeWatch rule overrides"
check "tells the agent not to run the commands" "$agent" "Don't run them yourself"

echo "--- lookout already installed ---"
mkdir -p "$TMP/config/plugins"
printf '{"version": 2, "plugins": {"lookout@acme-market": [], "ClaudeWatch@acme-market": []}}' \
  > "$TMP/config/plugins/installed_plugins.json"
out=$(run "$INSTALLED" "$TMP/config")
user=$(field "$out" 'd["systemMessage"]')
check "says every command is screened twice" "$user" "screened twice"
check "names the uninstall" "$user" "claude plugin uninstall ClaudeWatch@acme-market"
check_absent "drops the install" "$user" "claude plugin install lookout"

echo "--- a working copy (--plugin-dir) ---"
out=$(run "$PLUGIN_ROOT" "$TMP/empty")
user=$(field "$out" 'd["systemMessage"]')
check "falls back to the chris-peterson marketplace" "$user" "lookout@chris-peterson"

echo "--- an unreadable install record ---"
printf 'not json' > "$TMP/config/plugins/installed_plugins.json"
set +e
out=$(run "$INSTALLED" "$TMP/config"); rc=$?
set -e
check "still exits 0" "$rc" "0"
check "still shows the switch-over" "$out" "claude plugin install lookout@acme-market"

echo ""
echo "Results: ${PASS} passed, ${FAIL} failed"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
