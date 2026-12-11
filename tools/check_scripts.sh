#!/usr/bin/env bash
# Analyse statique de tous les scripts du projet (hors addons tiers).
# Échoue si un script contient une erreur de parsing, de typage, ou un
# avertissement promu en erreur (ex. déclaration non typée).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fail=0
count=0
while IFS= read -r f; do
  count=$((count + 1))
  out="$("$GODOT" --headless --path . --check-only -s "res://${f#./}" 2>&1)"
  if [ $? -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|^ERROR" <<<"$out"; then
    echo "✗ ${f#./}"
    grep -E "ERROR|at:" <<<"$out" | sed 's/^/    /'
    fail=1
  fi
done < <(find . -name "*.gd" -not -path "./addons/*" -not -path "./.godot/*" | sort)
if [ $fail -eq 0 ]; then
  echo "✓ $count scripts analysés, aucune erreur."
fi
exit $fail
