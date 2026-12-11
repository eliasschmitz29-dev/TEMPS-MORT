#!/usr/bin/env bash
# Vérification complète avant chaque rapport de phase :
# analyse des scripts → tests GUT → export web → test de fumée navigateur.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== 1/4 Analyse des scripts ==";  ./tools/check_scripts.sh
echo "== 2/4 Tests GUT ==";             ./tools/run_tests.sh | grep -E "passed|failed|Passing|Failing|Asserts|All tests"
echo "== 3/4 Export web ==";            ./tools/export_web.sh
echo "== 4/4 Test navigateur ==";       NODE_PATH="${NODE_PATH:-$(npm root -g)}" node tools/web_smoke_test.cjs
echo "== Vérification complète : OK =="
