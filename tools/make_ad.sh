#!/bin/bash
# Reklam videosu: tools/make_ad.sh <tr|en> <yatay|dikey> <çıktı.mp4>   (Godot, ffmpeg, xvfb gerekir)
# Film boyu proje ayarından geldiği için projenin geçici kopyasında çeker. Önce projede bir kez --import çalışmış olmalı.
set -e; O=$(realpath -m "$3"); cd "$(dirname "$0")/.."; P=$PWD; L=$1
if [ "$2" = dikey ]; then W=1080; H=1920; else W=1920; H=1080; fi
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir "$T/p"
cp -r .godot audio chars fonts lang scripts shaders tests textures tools main.tscn project.godot "$T/p/"
sed -i "s/viewport_width=.*/viewport_width=$W/; s/viewport_height=.*/viewport_height=$H/" "$T/p/project.godot"
# önce görüntüsüz hızlı deneme: betik hatası varsa dakikalarca çekmeden dur
XDG_DATA_HOME=$T timeout 60 ${GODOT:-godot} --headless --path "$T/p" --fixed-fps 30 -- --autotest --role=ad --lang=$L > "$T/log0" 2>&1 || { echo "deneme bitmedi"; grep -A4 ERROR "$T/log0"; exit 1; }
if grep -A4 "SCRIPT ERROR" "$T/log0"; then exit 1; fi
XDG_DATA_HOME=$T timeout ${LIMIT:-900} xvfb-run -a -s "-screen 0 ${W}x${H}x24" ${GODOT:-godot} --path "$T/p" --rendering-driver opengl3 --resolution ${W}x$H --fixed-fps 30 --write-movie "$T/a.avi" -- --autotest --role=ad --lang=$L > "$T/log" 2>&1 || true
if grep -A2 "SCRIPT ERROR" "$T/log"; then exit 1; fi
grep SAHNE "$T/log" || true
ffmpeg -y -loglevel error -i "$T/a.avi" -vf hqdn3d=2:1.5:7:7 -af "loudnorm=I=-15:TP=-1.5" -ar 48000 -c:v libx264 -preset faster -crf ${CRF:-25} -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$O"
