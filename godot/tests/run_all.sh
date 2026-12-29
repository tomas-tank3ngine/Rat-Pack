#!/bin/bash
# Runs every test. Usage: tests/run_all.sh [godot] [folder for pictures] [size]
cd "$(dirname "$0")/.." || exit 1
godot="${1:-godot}"
out="${2:-build/pictures}"
size="${3:-540x1170}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
"$godot" --headless --path . --import >"$out/import.log" 2>&1
pids=()
"$godot" --headless --path . -s tests/run_tests.gd >"$out/rules.log" 2>&1 & pids+=($!)
for part in first touch lose ending wide; do
	shape="$size"
	[ $part = wide ] && shape=1280x720
	XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a "$godot" --path . --resolution "$shape" --fixed-fps 60 \
		--audio-driver Dummy -s tests/screen_test.gd -- "$out" "$part" >"$out/$part.log" 2>&1 & pids+=($!)
done
failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
grep -hE "^FAIL|SCRIPT ERROR|Parse Error|checks, |: (passed|failed)$" "$out"/*.log
grep -qE "SCRIPT ERROR|Parse Error" "$out"/*.log && failed=1
[ $failed = 0 ] && echo "All tests passed" || echo "Some tests failed"
exit $failed
