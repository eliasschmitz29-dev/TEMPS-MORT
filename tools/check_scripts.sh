#!/usr/bin/env bash
# Analyse statique de tous les scripts du projet (hors addons tiers), dans le
# contexte complet du projet (autoloads connus). Échoue sur toute erreur de
# parsing, de typage, ou avertissement promu en erreur (déclaration non typée…).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
out="$("$GODOT" --headless --path . --script res://tools/check_scripts.gd 2>&1)"
status=$?
if [ $status -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Compile Error|CHECK_FAIL" <<<"$out"; then
  grep -E "SCRIPT ERROR|Parse Error|Compile Error|CHECK_FAIL|at:|ERROR" <<<"$out" | sed 's/^/    /'
  echo "✗ Analyse des scripts : erreurs détectées."
  exit 1
fi
summary="$(grep -o 'files=[0-9]*' <<<"$out" | cut -d= -f2)"
echo "✓ ${summary} scripts analysés dans le contexte du projet, aucune erreur."
