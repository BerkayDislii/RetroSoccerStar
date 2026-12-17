#!/usr/bin/env bash
# Tek ekran görüntüsü: tools/snap.sh <çıktı.png> [--rss-* seçenekleri...]
# Örn: tools/snap.sh /tmp/kadro.png --rss-career_screen=squad
set -uo pipefail
source "$(dirname "$0")/env.sh"
OUT="${1:?çıktı dosyası}"; shift
XV="$RSS_TC/xvfb/root/usr/bin/Xvfb"
if ! pgrep -x Xvfb >/dev/null; then (nohup "$XV" :99 -screen 0 1200x540x24 -nolisten tcp >/dev/null 2>&1 &); sleep 1.5; fi
cd "$RSS_ROOT/game"
DISPLAY=:99 timeout 60 "$GODOT" --path . --resolution 1200x540 --audio-driver Dummy -- --rss-snap="$OUT" --rss-snap_t="${RSS_SNAP_T:-3.0}" --rss-quit="${RSS_QUIT:-4.5}" "$@" 2>&1 | grep -E "SCRIPT ERROR|ERROR:|at: .*\.gd" | grep -v "resources still" | head -12
