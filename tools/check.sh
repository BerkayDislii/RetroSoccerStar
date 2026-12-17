#!/usr/bin/env bash
# Betik derleme denetimi: sınıf önbelleğini yeniler, sonra oyunu başsız açıp BÜTÜN betikleri yükler.
source "$(dirname "$0")/env.sh"
cd "$RSS_ROOT/game"
timeout 120 "$GODOT" --headless --path . --import >/dev/null 2>&1
timeout 120 "$GODOT" --headless --path . --audio-driver Dummy -- --rss-compile=1 2>&1 | grep -E "Parse Error|Compile Error|at: GDScript::reload|DERLENEMEDİ|RSS_COMPILE" | sed 's/SCRIPT ERROR: //' | awk '!seen[$0]++' | head -${1:-30}
