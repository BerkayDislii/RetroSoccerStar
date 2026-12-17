#!/usr/bin/env bash
# Başsız test koşucusu:  tools/test.sh <test> [parametreler]
# Örn: tools/test.sh smoke 3     tools/test.sh series 30 65 65 dengeli pasci
set -uo pipefail
source "$(dirname "$0")/env.sh"
cd "$RSS_ROOT/game"
"$GODOT" --headless --path . -s res://tests/run.gd -- "$@" 2>&1 | grep -v "^Godot Engine v"
exit "${PIPESTATUS[0]}"
