#!/usr/bin/env bash
# Captures réelles de tous les niveaux (ou de certains) + page HTML.
# Usage : ./tools/capture.sh <phase> [--before=<phase>] [--levels=a,b] [--settle=N]
# Dans le conteneur : Xvfb + OpenGL (llvmpipe). Sur une machine avec écran, xvfb-run est ignoré s'il manque.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
PHASE="${1:?usage: tools/capture.sh <phase> [--before=<phase>] [--levels=a,b]}"; shift
BEFORE=""; PASS=()
for a in "$@"; do case "$a" in --before=*) BEFORE="${a#--before=}";; *) PASS+=("$a");; esac; done
RUN=(godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tools/capture_shots.gd -- "--phase=$PHASE" "${PASS[@]}")
if [[ -z "${DISPLAY:-}" ]] && command -v xvfb-run >/dev/null; then
  RUN=(xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}")
fi
set +e
"${RUN[@]}" > build/capture.log 2>&1; STATUS=$?
set -e
grep -E "CAPTURE_|SCRIPT ERROR|capture_shots" build/capture.log || true
if [[ $STATUS -ne 0 ]]; then echo "Échec des captures (code $STATUS), voir build/capture.log"; exit $STATUS; fi
python3 tools/make_capture_page.py "$PHASE" ${BEFORE:+--before "$BEFORE"}
