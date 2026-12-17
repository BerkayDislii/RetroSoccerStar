#!/usr/bin/env bash
# Oyunu sanal ekranda (Xvfb, yazılımsal GL) çalıştırır ve ekran görüntüleri alır.
#   tools/run_visual.sh <çıktı_klasörü> [süre_sn] [ek --rss-* seçenekleri...]
# Örn: tools/run_visual.sh /tmp/shots 20 --rss-auto=quick
set -uo pipefail
source "$(dirname "$0")/env.sh"
OUT="${1:?çıktı klasörü}"; DUR="${2:-15}"; shift 2 || true
mkdir -p "$OUT"
XV="$RSS_TC/xvfb/root/usr/bin/Xvfb"
if ! pgrep -x Xvfb >/dev/null; then
	(nohup "$XV" :99 -screen 0 ${RSS_SCREEN:-1200x540}x24 -nolisten tcp >/dev/null 2>&1 &)
	sleep 1.5
fi
cd "$RSS_ROOT/game"
DISPLAY=:99 timeout $((DUR + 30)) "$GODOT" --path . --resolution ${RSS_SCREEN:-1200x540} --audio-driver Dummy -- --rss-shots="$OUT" --rss-quit="$DUR" "$@" 2>&1 | grep -vE "^Godot Engine|^OpenGL API|^$" | head -40
