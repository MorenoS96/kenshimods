#!/usr/bin/env bash
# Run every repo check with one command.
#
# Order: validate.sh first (it is the AGENTS.md rule-4 gate), then its fixture
# tests, then the records check and the Beastforge settings-reader test.
# validate.sh is not cwd-independent by design — test-validate.sh runs it with
# cwd inside each fixture temp dir — so this script cd's to the repo root and
# calls everything with relative paths, which makes it work from any cwd.
# A failing check does not stop the run: every problem shows up in one pass.
set -u

cd "$(dirname "$0")/.."

checks=0
green=0
failed=""

run_check() {
  script="$1"
  echo "== $script"
  "$script"
  code=$?
  checks=$((checks + 1))
  if [ "$code" -eq 0 ]; then
    green=$((green + 1))
    echo "GREEN $script"
  else
    failed="$failed $script"
    echo "RED $script (exit $code)"
  fi
}

run_check ./scripts/validate.sh
run_check ./scripts/test-validate.sh
run_check ./scripts/test-records.py
run_check ./scripts/test-lua-settings.py

echo "-----"
echo "$checks checks, $green green"
if [ "$green" -ne "$checks" ]; then
  echo "FAILED:$failed"
  exit 1
fi
exit 0
