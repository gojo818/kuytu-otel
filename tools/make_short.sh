#!/bin/bash
# 15 saniyelik kısa sürüm: tools/make_short.sh <uzun.mp4> <kısa.mp4>  (kesim yerleri make_ad.sh çıktısındaki SAHNE satırlarından)
g=$1; o=$2; f=""; c=""; i=0
for s in "17.6 21.3" "24.33 27.2" "27.35 29.6" "34.9 41.8"; do set -- $s
f="$f[0:v]trim=$1:$2,setpts=PTS-STARTPTS[v$i];[0:a]atrim=$1:$2,asetpts=PTS-STARTPTS,afade=t=in:d=0.03[a$i];"; c="$c[v$i][a$i]"; i=$((i+1)); done
ffmpeg -y -loglevel error -i $g -filter_complex "$f${c}concat=n=$i:v=1:a=1[v][a]" -map "[v]" -map "[a]" -c:v libx264 -preset faster -crf 25 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart $o
