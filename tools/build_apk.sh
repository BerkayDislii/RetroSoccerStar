#!/usr/bin/env bash
# APK derler.
#   tools/build_apk.sh            -> build/RetroSoccerStar.apk (arm64-v8a + armeabi-v7a, kişisel sürüm anahtarıyla imzalı)
#   tools/build_apk.sh emu        -> build/RetroSoccerStar-emu-x86_64.apk (emülatör denemesi, aynı anahtar)
# Sürüm anahtarı .signing/ klasöründedir ve depoya girmez.
set -euo pipefail
source "$(dirname "$0")/env.sh"
rss_patch_editor_settings

if [ ! -f "$RSS_ROOT/.signing/release.keystore" ]; then
	echo "HATA: .signing/release.keystore yok. tools/setup_toolchain.sh çalıştırın." >&2
	exit 1
fi
set -a; source "$RSS_ROOT/.signing/release.env"; set +a
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RSS_ROOT/.signing/release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$RSS_RELEASE_KEYSTORE_USER"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$RSS_RELEASE_KEYSTORE_PASSWORD"

PRESET="Android"; OUT="$RSS_ROOT/build/RetroSoccerStar.apk"
if [ "${1:-}" = "emu" ]; then PRESET="AndroidEmu"; OUT="$RSS_ROOT/build/RetroSoccerStar-emu-x86_64.apk"; fi

mkdir -p "$RSS_ROOT/build"
rm -f "$OUT"
cd "$RSS_ROOT/game"
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "$PRESET" "$OUT" 2>&1 | grep -v "^\s*$" | grep -viE "^\[ *[0-9]+% *\]|DONE" || true

if [ ! -f "$OUT" ]; then echo "HATA: APK üretilmedi." >&2; exit 1; fi
echo "--- İmza doğrulaması"
"$APKSIGNER" verify --verbose --print-certs "$OUT" | grep -E "Verified using|Verifies|certificate DN|SHA-256 digest" | head -8
echo "--- Paket bilgisi"
"$AAPT2" dump badging "$OUT" | grep -E "^package|^sdkVersion|^targetSdkVersion|^native-code|^uses-permission|application-label:" || true
ls -la "$OUT"
