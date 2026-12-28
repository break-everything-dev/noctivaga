#!/usr/bin/env bash
# Runs the unit and play tests headless. Arguments go to GUT, for example:
#
#   tools/qa/run_tests.sh -gselect=test_diskos
#
# GODOT names the Godot to use (default: godot).
set -euo pipefail
cd "$(dirname "$0")/../.."
godot=${GODOT:-godot}
# The tests write settings and progress; they must never meet a real player's.
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
export XDG_DATA_HOME="$home"
if [ ! -d .godot ]; then "$godot" --headless --path . --import >/dev/null 2>&1; fi
"$godot" --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd \
	-gconfig=res://tests/gutconfig.json "$@"
