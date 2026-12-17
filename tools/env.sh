#!/usr/bin/env bash
# Ortak ortam değişkenleri. Diğer betikler bunu "source" eder.
# Araç sürümleri burada sabitlenir.
export RSS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export RSS_TC="$RSS_ROOT/.toolchain"

export GODOT_VERSION="4.7.2-stable"
export JDK_DIRNAME="jdk-17.0.21+9"
export ANDROID_CMDLINE_TOOLS_ZIP="commandlinetools-linux-16111833_latest.zip"
export ANDROID_BUILD_TOOLS="35.0.1"
export ANDROID_PLATFORM="android-35"
export ANDROID_EMU_IMAGE="system-images/android-35/default/x86_64"

export GODOT="$RSS_TC/godot/Godot_v${GODOT_VERSION}_linux.x86_64"
export JAVA_HOME="$RSS_TC/jdk/$JDK_DIRNAME"
export ANDROID_HOME="$RSS_TC/android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_AVD_HOME="$RSS_TC/avd"
export ANDROID_USER_HOME="$RSS_TC/android-user"
export ADB="$ANDROID_HOME/platform-tools/adb"
export APKSIGNER="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS/apksigner"
export AAPT2="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS/aapt2"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"

# Godot düzenleyici ayarlarına (kendi içinde/self-contained kip) SDK yollarını yaz.
rss_patch_editor_settings() {
	local es="$RSS_TC/godot/editor_data/editor_settings-4.7.tres"
	if [ ! -f "$es" ]; then
		(cd "$RSS_ROOT/game" && "$GODOT" --headless --editor --quit >/dev/null 2>&1)
	fi
	sed -i \
		-e "s|^export/android/java_sdk_path = .*|export/android/java_sdk_path = \"$JAVA_HOME\"|" \
		-e "s|^export/android/android_sdk_path = .*|export/android/android_sdk_path = \"$ANDROID_HOME\"|" \
		-e "s|^export/android/debug_keystore = .*|export/android/debug_keystore = \"$RSS_ROOT/.signing/debug.keystore\"|" \
		"$es"
}
