#!/usr/bin/env bash
# Précalcule les LightmapGI des scènes données (éditeur Godot sous Xvfb + Vulkan local).
# Prérequis Linux : pilote Vulkan (ex. mesa-vulkan-drivers / lavapipe en rendu logiciel).
# Usage : ./tools/bake_lightmaps.sh res://scenes/levels/level_x.tscn [...]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
[[ $# -ge 1 ]] || { echo "usage: $0 res://scene.tscn [...]"; exit 2; }
SCENES="$(IFS=';'; echo "$*")"
RUN=(godot --editor --path . --rendering-driver opengl3)
if [[ -z "${DISPLAY:-}" ]] && command -v xvfb-run >/dev/null; then
  RUN=(xvfb-run -a -s "-screen 0 1600x900x24" "${RUN[@]}")
fi
set +e
TM_BAKE_SCENES="$SCENES" timeout 900 "${RUN[@]}" > build/bake.log 2>&1; STATUS=$?
set -e
grep -E "TM_BAKE|ERROR" build/bake.log | grep -v "ALSA\|audio" || true
exit $STATUS
