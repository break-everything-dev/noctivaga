#!/usr/bin/env bash
# Lets the autopilot play and fails on any script error, stall or death loop.
#
#   tools/qa/autoplay.sh                 the whole journey, or while chapters are still missing,
#                                        the arena and every chapter there is
#   tools/qa/autoplay.sh circle house    single chapters
#
# GODOT names the Godot to use (default: godot). LIMIT is the most seconds one run may take.
set -uo pipefail
cd "$(dirname "$0")/../.."
godot=${GODOT:-godot}
limit=${LIMIT:-1800}
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0

play() {
	echo "== autoplay: ${1:-whole journey}"
	# --fixed-fps lets a headless run go as fast as the processor allows with exact timing.
	timeout "$limit" "$godot" --headless --path . --fixed-fps 60 -- \
		--autoplay ${1:+--chapter="$1"} >"$log" 2>&1
	local code=$?
	grep '^AUTOPLAY' "$log"
	# The engine counts what a sudden quit leaves behind (a sound still ringing); that is not a fault.
	sed -i -E '/^ERROR: .*(still in use|leaked) at exit/d' "$log"
	if grep -qE '^(SCRIPT |USER )?ERROR' "$log"; then
		grep -E -A4 '^(SCRIPT |USER )?ERROR' "$log" | head -60
		code=1
	fi
	[ "$code" -eq 124 ] && echo "ran longer than ${limit}s"
	if [ "$code" -ne 0 ]; then
		echo "FAILED (${1:-whole journey})"
		failed=1
	fi
}

if [ $# -eq 0 ]; then
	missing=0
	set -- arena
	for id in $(sed -n 's/.*"id": "\([a-z_]*\)".*/\1/p' data/chapters.json); do
		if [ -f "src/chapters/$id/$id.tscn" ]; then set -- "$@" "$id"; else missing=1; fi
	done
	[ "$missing" -eq 0 ] && set -- ""
fi
if [ -z "$1" ]; then
	play ""
else
	for chapter in "$@"; do play "$chapter"; done
fi
exit $failed
