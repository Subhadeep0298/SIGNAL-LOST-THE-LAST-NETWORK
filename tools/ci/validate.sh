#!/usr/bin/env bash
# Validates the Godot project: imports assets, compiles every script and
# loads every data resource. Logs go to ci-logs/. Non-zero exit on any error.
set -uo pipefail
GODOT="${GODOT:-godot}"
mkdir -p ci-logs
"$GODOT" --version | tee ci-logs/godot-version.txt

echo "== Import"
timeout 900 "$GODOT" --headless --path . --import > ci-logs/import.log 2>&1
import_code=$?
if [ $import_code -ne 0 ]; then echo "Import exited with $import_code"; tail -50 ci-logs/import.log; exit 1; fi
if grep -nE "SCRIPT ERROR|Parse Error|Failed to load script|Failed loading resource" ci-logs/import.log; then
  echo "Import reported script or resource errors (see above)"; exit 1
fi

echo "== Scripts and resources"
timeout 600 "$GODOT" --headless --path . --script res://tools/ci/check_scripts.gd > ci-logs/validate.log 2>&1
code=$?
cat ci-logs/validate.log | grep -E "VALIDATION|FAILED|SCRIPT ERROR|Parse Error" || true
if [ $code -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error" ci-logs/validate.log; then
  echo "Validation failed"; exit 1
fi
grep -q "VALIDATION: .* 0 failed" ci-logs/validate.log || { echo "Validation did not finish"; exit 1; }
echo "Validation passed"

echo "== Asset budgets"
timeout 300 "$GODOT" --headless --path . --script res://tools/assets/validate_assets.gd > ci-logs/assets.log 2>&1
acode=$?
grep -E "^(OK|FAIL)|ASSETS:" ci-logs/assets.log || true
if [ $acode -ne 0 ] || ! grep -q "ASSETS: .* 0 failed" ci-logs/assets.log; then
  echo "Asset validation failed"; exit 1
fi
echo "Assets passed"
