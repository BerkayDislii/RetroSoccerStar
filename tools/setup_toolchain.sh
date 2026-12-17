#!/usr/bin/env bash
# Araç zincirini proje içine (.toolchain/) kurar. Yönetici (sudo) yetkisi gerekmez.
# Sürümler tools/env.sh içinde sabitlidir.
#
# NOT: Bu betik, ilk kurulumda elle çalıştırılan adımların derlenmiş hâlidir. Adımların her biri
# 2026-11-14'te Linux Mint 22.3 (x86_64) üzerinde çalıştırılıp doğrulandı; betiğin kendisi
# boş bir makinede baştan sona ayrıca denenmedi.
#
# İndirilenler (resmî kaynaklar):
#   - Godot 4.7.2-stable düzenleyici + dışa aktarma şablonları (github.com/godotengine/godot, SHA-512 doğrulamalı)
#   - Eclipse Temurin OpenJDK 17 (api.adoptium.net)
#   - Android komut satırı araçları, platform-tools, build-tools 35.0.1, platform android-35 (dl.google.com)
#   - İsteğe bağlı: emülatör + Android 15 x86_64 sistem imajı, Xvfb (ekran dışı çizim testi)
# Android SDK lisansları `sdkmanager --licenses` ile kabul edilir; betiği çalıştırmak bu kabulü içerir.
set -euo pipefail
source "$(dirname "$0")/env.sh"
WITH_EMU="${1:-}"
mkdir -p "$RSS_TC/dl" "$RSS_TC/godot" "$RSS_TC/jdk" "$RSS_TC/android-sdk" "$RSS_ROOT/.signing" "$RSS_ROOT/build"
cd "$RSS_TC/dl"

BASE="https://github.com/godotengine/godot/releases/download/$GODOT_VERSION"
[ -f SHA512-SUMS.txt ] || curl -fsSL -O "$BASE/SHA512-SUMS.txt"
for f in "Godot_v${GODOT_VERSION}_linux.x86_64.zip" "Godot_v${GODOT_VERSION}_export_templates.tpz"; do
	[ -f "$f" ] || curl -fL -C - -O "$BASE/$f"
	grep " $f\$" SHA512-SUMS.txt | sha512sum -c -
done
unzip -q -o "Godot_v${GODOT_VERSION}_linux.x86_64.zip" -d "$RSS_TC/godot"
touch "$RSS_TC/godot/._sc_"     # kendi içinde (self-contained) kip: ayarlar ve şablonlar proje içinde kalır
TV="${GODOT_VERSION/-stable/.stable}"
mkdir -p "$RSS_TC/godot/editor_data/export_templates/$TV"
unzip -q -o -j "Godot_v${GODOT_VERSION}_export_templates.tpz" templates/android_debug.apk templates/android_release.apk templates/android_source.zip templates/version.txt \
	-d "$RSS_TC/godot/editor_data/export_templates/$TV"

if [ ! -d "$JAVA_HOME" ]; then
	[ -f jdk17.tar.gz ] || curl -fL -o jdk17.tar.gz "https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"
	tar -xzf jdk17.tar.gz -C "$RSS_TC/jdk"
	echo "JDK klasörü: $(ls "$RSS_TC/jdk") (tools/env.sh içindeki JDK_DIRNAME ile aynı olmalı)"
fi

if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
	[ -f "$ANDROID_CMDLINE_TOOLS_ZIP" ] || curl -fL -O "https://dl.google.com/android/repository/$ANDROID_CMDLINE_TOOLS_ZIP"
	mkdir -p "$ANDROID_HOME/cmdline-tools"
	unzip -q -o "$ANDROID_CMDLINE_TOOLS_ZIP" -d "$ANDROID_HOME/cmdline-tools"
	rm -rf "$ANDROID_HOME/cmdline-tools/latest"
	mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
fi
SM="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
yes | "$SM" --sdk_root="$ANDROID_HOME" --licenses >/dev/null 2>&1 || true
"$SM" --sdk_root="$ANDROID_HOME" "platform-tools" "build-tools;$ANDROID_BUILD_TOOLS" "platforms;$ANDROID_PLATFORM"

if [ "$WITH_EMU" = "emu" ]; then
	"$SM" --sdk_root="$ANDROID_HOME" "emulator" "${ANDROID_EMU_IMAGE//\//;}"
	mkdir -p "$RSS_TC/xvfb" && cd "$RSS_TC/xvfb"
	if [ ! -x root/usr/bin/Xvfb ]; then
		apt download xvfb >/dev/null 2>&1 || true
		[ -f xvfb.tar.gz ] && tar -xzf xvfb.tar.gz
		DEB="$(ls xvfb_*.deb xvfb/xvfb_*.deb 2>/dev/null | head -1)"
		[ -n "$DEB" ] && dpkg -x "$DEB" root
	fi
fi

# İmza anahtarları (depoya girmez). Sürüm anahtarı yalnızca yoksa üretilir: mevcut anahtarın
# korunması, güncellemelerin eski kurulumun üzerine yazılabilmesi (kayıtların kalması) için şarttır.
cd "$RSS_ROOT"
umask 077
if [ ! -f .signing/debug.keystore ]; then
	keytool -genkeypair -keystore .signing/debug.keystore -storepass android -keypass android -alias androiddebugkey \
		-keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi
if [ ! -f .signing/release.keystore ]; then
	PW="$(python3 -c "import secrets,string; print(''.join(secrets.choice(string.ascii_letters+string.digits) for _ in range(28)))")"
	keytool -genkeypair -keystore .signing/release.keystore -storepass "$PW" -keypass "$PW" -alias retrosoccerstar \
		-keyalg RSA -keysize 4096 -validity 20000 -dname "CN=Retro Soccer Star Personal Build"
	printf 'RSS_RELEASE_KEYSTORE_USER=retrosoccerstar\nRSS_RELEASE_KEYSTORE_PASSWORD=%s\n' "$PW" > .signing/release.env
	echo "YENİ sürüm anahtarı üretildi: .signing/ klasörünü YEDEKLEYİN. Kaybolursa yeni APK eskisinin üzerine kurulamaz."
fi
umask 022
rss_patch_editor_settings
echo "Araç zinciri hazır. APK için: tools/build_apk.sh"
