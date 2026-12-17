#!/usr/bin/env bash
# Emülatör yardımcıları.
#   tools/emu.sh start        -> AVD yoksa oluşturur, penceresiz başlatır, açılışı bekler
#   tools/emu.sh stop
#   tools/emu.sh install      -> emülatör APK'sını kurar
#   tools/emu.sh run          -> uygulamayı başlatır
#   tools/emu.sh shot DOSYA   -> ekran görüntüsü alır
#   tools/emu.sh airplane on|off
set -euo pipefail
source "$(dirname "$0")/env.sh"
AVD=rss_test
PKG=com.retrosoccerstar.game
ACT=com.godot.game.GodotAppLauncher

case "${1:-}" in
start)
	mkdir -p "$ANDROID_AVD_HOME" "$ANDROID_USER_HOME"
	if ! "$ANDROID_HOME/emulator/emulator" -list-avds 2>/dev/null | grep -qx "$AVD"; then
		echo no | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd -n "$AVD" -k "${ANDROID_EMU_IMAGE//\//;}" -d pixel_6 --force >/dev/null
		cat >> "$ANDROID_AVD_HOME/$AVD.avd/config.ini" <<-EOF
		hw.ramSize=3072
		hw.keyboard=yes
		hw.gpu.enabled=yes
		disk.dataPartition.size=4G
		EOF
	fi
	if "$ADB" devices | grep -q "emulator-.*device"; then echo "emülatör zaten çalışıyor"; exit 0; fi
	nohup "$ANDROID_HOME/emulator/emulator" -avd "$AVD" -no-window -no-audio -no-boot-anim -no-snapshot \
		-gpu "${RSS_EMU_GPU:-swangle_indirect}" -netdelay none -netspeed full > "$RSS_TC/emulator.log" 2>&1 &
	"$ADB" wait-for-device
	for i in $(seq 1 180); do
		if [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then echo "açılış tamam (${i}s)"; exit 0; fi
		sleep 1
	done
	echo "HATA: emülatör açılmadı" >&2; exit 1
	;;
stop)
	"$ADB" emu kill || true
	;;
install)
	"$ADB" install -r "${2:-$RSS_ROOT/build/RetroSoccerStar-emu-x86_64.apk}"
	;;
run)
	"$ADB" shell am force-stop $PKG || true
	"$ADB" logcat -c || true
	"$ADB" shell am start -n $PKG/$ACT
	;;
shot)
	"$ADB" exec-out screencap -p > "${2:?dosya adı gerekli}"
	;;
airplane)
	if [ "${2:-on}" = "on" ]; then "$ADB" shell cmd connectivity airplane-mode enable; else "$ADB" shell cmd connectivity airplane-mode disable; fi
	"$ADB" shell settings get global airplane_mode_on
	;;
*)
	echo "kullanım: emu.sh start|stop|install|run|shot|airplane" >&2; exit 2
	;;
esac
