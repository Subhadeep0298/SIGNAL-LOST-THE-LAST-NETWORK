#!/bin/bash
# Runs every test suite in parallel, each with its own user:// folder.
# Usage: tests/run_all.sh [suite ...]     Logs: /tmp/signal_lost_tests/<suite>.log
cd "$(dirname "$0")/.." || exit 1
OUT=/tmp/signal_lost_tests
mkdir -p "$OUT"
SUITES=("$@")
[ ${#SUITES[@]} -eq 0 ] && SUITES=(data circuits signal save playthrough polish survivors districts labs rf net env auto story supply dlg saga look)
run() {
	mkdir -p "$OUT/home_$1"
	ONLY=$1 XDG_DATA_HOME="$OUT/home_$1" timeout 600 godot --headless --path . --script res://tests/run_tests.gd > "$OUT/$1.log" 2>&1
	printf '%-12s %s\n' "$1" "$(grep '^RESULT' "$OUT/$1.log" || echo 'DID NOT FINISH')"
	grep -E '^  FAIL|SCRIPT ERROR|Parse Error' "$OUT/$1.log" | sort | uniq -c
	grep -q '^RESULT: .* 0 failed' "$OUT/$1.log" && ! grep -q 'SCRIPT ERROR' "$OUT/$1.log"
}
export -f run; export OUT
printf '%s\n' "${SUITES[@]}" | xargs -P "$(nproc)" -I{} bash -c 'run {}'
