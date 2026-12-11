#!/usr/bin/env bash
# Export release Web (mono-thread) vers build/web/, puis affiche le poids du build.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" build/web/index.html 2>&1 | grep -E "ERROR|WARNING" && { echo "Export : erreurs détectées"; exit 1; }
test -f build/web/index.wasm || { echo "Export : index.wasm absent"; exit 1; }
grep -q "GODOT_THREADS_ENABLED = false" build/web/index.html || { echo "Export : threads activés !"; exit 1; }
echo "Poids du build : $(du -sh build/web | cut -f1) (wasm gzip -9 : $(gzip -9 -c build/web/index.wasm | wc -c | awk '{printf "%.1f Mo", $1/1048576}'))"
