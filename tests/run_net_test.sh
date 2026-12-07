#!/usr/bin/env bash
# Runs the solo test and a full four-player session as separate headless processes.
# Usage: GODOT=/path/to/godot_console.exe tests/run_net_test.sh
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot_console}"
run() { timeout 70 "$GODOT" --headless --path . res://tests/net_test.tscn -- "$@" 2>&1; }

status=0
pids=()
run solo || status=1
run combat || status=1
run items || status=1
run skills || status=1
run quit_write || status=1
run quit_check || status=1
run packs || status=1
run cellar || status=1
run chests || status=1
run daggers || status=1
run village || status=1
run welcome || status=1
run host & pids+=($!)
sleep 1
run oldversion || status=1
run watcher & pids+=($!)
run watcher2 & pids+=($!)
run mover & pids+=($!)
sleep 3
run extra || status=1
for pid in "${pids[@]}"; do wait "$pid" || status=1; done

[ $status = 0 ] && echo "ALL PASSED" || echo "SOME TESTS FAILED"
exit $status
