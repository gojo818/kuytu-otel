#!/bin/bash
# Meta Quest (2/3/3S/Pro) APK'sı. Telefon ve PC derlemesine dokunmamak için projenin geçici kopyasında çalışır.
# Gerekenler: ANDROID_HOME (platforms;android-36, build-tools;36.1.0, platform-tools), Java 17+,
#   VENDORS = açılmış godotopenxrvendorsaddon.zip (5.2.1), ANDROID_SOURCE = şablonlardaki android_source.zip
set -e; cd "$(dirname "$0")/.."; P=$PWD; mkdir -p build
KEYSTORE=${KEYSTORE:-$P/kuytu.keystore}; KEYPASS=${KEYPASS:-kuytu-debug}
V=4.7.2.stable; G=${GODOT:-godot}
ANDROID_SOURCE=${ANDROID_SOURCE:-$HOME/.local/share/godot/export_templates/$V/android_source.zip}
: "${ANDROID_HOME:?}" "${VENDORS:?}"; [ -f "$KEYSTORE" ]
JH=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
W=${WORK:-$(mktemp -d)}; mkdir -p "$W"
cp -r fonts scripts shaders audio textures chars lang main.tscn project.godot "$W"/ 
mkdir -p "$W/addons" "$W/android/build"; cp -r "$VENDORS/asset/addons/godotopenxrvendors" "$W/addons/"
unzip -qo "$ANDROID_SOURCE" -d "$W/android/build"; echo -n "$V" > "$W/android/.build_version"; touch "$W/android/build/.gdignore"
# Maven Central istek sınırı koyabildiği için Google'ın resmî aynası; ön sürüm deposu gerekmez
MIRROR=${MAVEN_MIRROR:-https://maven-central.storage-download.googleapis.com/maven2/}
sed -i "s#mavenCentral()#maven { url \"$MIRROR\" }#; /maven-snapshots/d" "$W"/android/build/{build,settings}.gradle
python3 - "$W" <<'P'
import sys,re
w=sys.argv[1]; s=open(w+'/project.godot').read()
s+='''
[rendering]
anti_aliasing/quality/msaa_3d=2

[xr]
openxr/enabled=true
openxr/startup_alert=false
openxr/reference_space=0
openxr/foveation_level=2
openxr/foveation_dynamic=true
openxr/foveation_eye_tracked=false
shaders/enabled=true
'''
open(w+'/project.godot','w').write(s)
e=open('export_presets.cfg').read().split('[preset.1]')[0]
e=e.replace('name="Android"','name="Quest"').replace('gradle_build/use_gradle_build=false','gradle_build/use_gradle_build=true\ngradle_build/export_format=0\ngradle_build/min_sdk="29"\ngradle_build/target_sdk="34"')
e=e.replace('architectures/armeabi-v7a=true','architectures/armeabi-v7a=false').replace('com.kuytu.otel"','com.kuytu.otel.quest"').replace('name="Don\'t Let Them Up"','name="Don\'t Let Them Up VR"')
e+='''xr_features/xr_mode=1
xr_features/enable_meta_plugin=true
meta_xr_features/quest_1_support=false
meta_xr_features/quest_2_support=true
meta_xr_features/quest_3_support=true
meta_xr_features/quest_pro_support=true
'''
open(w+'/export_presets.cfg','w').write(e)
P
export XDG_CONFIG_HOME="$W/.cfg"; mkdir -p "$XDG_CONFIG_HOME/godot"; touch "$W/.cfg/.gdignore"
printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' "$ANDROID_HOME" "$JH" > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$KEYSTORE GODOT_ANDROID_KEYSTORE_RELEASE_USER=kuytu GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$KEYPASS
$G --headless --path "$W" --import || true
rm -f "$P/build/DontLetThemUp-Quest3.apk"
$G --headless --path "$W" --export-release Quest "$P/build/DontLetThemUp-Quest3.apk"
ls -la "$P/build/DontLetThemUp-Quest3.apk"
