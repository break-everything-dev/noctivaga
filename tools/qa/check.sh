#!/usr/bin/env bash
# Everything that must pass before merging: format, lint, tests, story data, hygiene.
#
#   tools/qa/check.sh          all of it
#   tools/qa/check.sh --quick  without the tests
#
# Needs gdformat and gdlint (pip install -r tools/qa/requirements.txt) and Godot (GODOT, default:
# godot). It checks and never changes anything; to format, run: gdformat src tests
set -uo pipefail
cd "$(dirname "$0")/../.."
failed=()

step() {
	local name=$1
	shift
	echo "== $name"
	"$@" || failed+=("$name")
}

step "format" gdformat --check src tests
step "lint" gdlint src tests
step "story" python3 tools/story/validate_script.py
step "hygiene" python3 tools/qa/hygiene.py
[ "${1:-}" = "--quick" ] || step "tests" tools/qa/run_tests.sh -glog=0

if [ ${#failed[@]} -gt 0 ]; then
	echo "FAILED: ${failed[*]}"
	exit 1
fi
echo "All checks passed."
