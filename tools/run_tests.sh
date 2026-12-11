#!/usr/bin/env bash
# Lance toute la suite GUT en headless. Code de sortie ≠ 0 si un test échoue.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
mkdir -p tests/reports
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "$@"
