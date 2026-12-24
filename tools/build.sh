#!/bin/bash
# APK + EXE derler. Gerekenler: Godot 4.7.2 + export şablonları, Java, apksigner, imza anahtarı (KEYSTORE/KEYPASS).
set -e; cd "$(dirname "$0")/.."; mkdir -p build
KEYSTORE=${KEYSTORE:-$PWD/kuytu.keystore}; KEYPASS=${KEYPASS:-kuytu-debug}
[ -f "$KEYSTORE" ] || keytool -genkeypair -keystore "$KEYSTORE" -storepass "$KEYPASS" -keypass "$KEYPASS" -alias kuytu -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=KUYTU" 2>/dev/null
SDK=${ANDROID_HOME:-$HOME/.kuytu-sdk}
if [ ! -d "$SDK/build-tools" ]; then
  mkdir -p "$SDK/build-tools/35.0.0" "$SDK/platform-tools"
  ln -sf "$(command -v apksigner)" "$SDK/build-tools/35.0.0/apksigner"; ln -sf /bin/true "$SDK/platform-tools/adb"
fi
JH=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
CFG=${XDG_CONFIG_HOME:-$HOME/.config}/godot; mkdir -p "$CFG"
F="$CFG/editor_settings-4.7.tres"
[ -f "$F" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$F"
sed -i '/^export\/android\/\(android_sdk_path\|java_sdk_path\) /d' "$F"
sed -i "s|^\[resource\]|[resource]\nexport/android/android_sdk_path = \"$SDK\"\nexport/android/java_sdk_path = \"$JH\"|" "$F"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$KEYSTORE GODOT_ANDROID_KEYSTORE_RELEASE_USER=kuytu GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$KEYPASS
G=${GODOT:-godot}
$G --headless --import >/dev/null 2>&1 || true
$G --headless --export-release Android build/DontLetThemUp.apk
$G --headless --export-release Windows build/DontLetThemUp.exe
ls -la build
