#!/bin/bash
# Tüm testleri paralel çalıştırır: solo + VR (başlıksız) + MQTT çifti + LAN çifti. GODOT=... ile motor seçilebilir.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d)
if $G --headless --import 2>&1 | grep -A1 -E 'SCRIPT ERROR|Parse Error'; then echo 'DERLEME HATASI'; exit 1; fi
printf 'listener 18831 127.0.0.1\nprotocol websockets\nallow_anonymous true\n' > $T/m.conf
MP=""; if [ -z "$BROKER" ]; then mosquitto -c $T/m.conf >/dev/null 2>&1 & MP=$!; BROKER=ws://127.0.0.1:18831/mqtt; sleep .5; fi
r() { XDG_DATA_HOME=$T/$1 timeout 110 $G --headless -- --autotest "${@:2}" > $T/$1.log 2>&1; }
P=()
r solo --role=solo & P+=($!)
r pilot --role=pilot & P+=($!)
r vr --role=vr --vrsim & P+=($!)
for n in mqtt lan; do
  r $n-host --role=host --net=$n --broker=$BROKER --codefile=$T/$n.code & P+=($!)
  r $n-join --role=join --net=$n --broker=$BROKER --codefile=$T/$n.code & P+=($!)
done
wait "${P[@]}"; [ -n "$MP" ] && kill $MP
bad=0
for l in $T/*.log; do
  echo "== $(basename $l)"; grep -E "^(ok|TEST|   (bot|çöz))|SCRIPT ERROR|Parse Error" $l | grep -v "   at:"
  grep -q "TEST PASS" $l && ! grep -qE "TEST FAIL|SCRIPT ERROR" $l || bad=1
done
[ $bad = 0 ] && echo "HEPSİ GEÇTİ" || echo "BAŞARISIZ"; exit $bad
