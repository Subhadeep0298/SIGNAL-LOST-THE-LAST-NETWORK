#!/usr/bin/env bash
# Runs the automated test suite headless. Full log in ci-logs/tests.log.
# Fails if the runner exits non-zero, any check fails, the RESULT line is
# missing (crash or hang), or a GDScript runtime error was printed.
set -uo pipefail
GODOT="${GODOT:-godot}"
mkdir -p ci-logs
timeout 1500 "$GODOT" --headless --path . --script res://tests/run_tests.gd 2>&1 | tee ci-logs/tests.log
code=${PIPESTATUS[0]}
grep -E "^\s+FAIL" ci-logs/tests.log > ci-logs/failures.txt || true
result=$(grep -E "^RESULT:" ci-logs/tests.log | tail -1)
echo "Exit code: $code"
echo "${result:-RESULT line missing}"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### Test suite"
    echo ""
    echo "\`${result:-RESULT line missing (crash or timeout)}\`"
    if [ -s ci-logs/failures.txt ]; then echo ""; echo '```'; cat ci-logs/failures.txt; echo '```'; fi
  } >> "$GITHUB_STEP_SUMMARY"
fi
[ $code -eq 0 ] || { echo "Test runner exited with $code"; exit 1; }
[[ "$result" =~ ^RESULT:\ [0-9]+\ passed,\ 0\ failed ]] || { echo "Tests failed or did not finish"; exit 1; }
if grep -nE "SCRIPT ERROR" ci-logs/tests.log; then echo "GDScript runtime errors during tests"; exit 1; fi
echo "All tests passed"
