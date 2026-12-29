. $W/src/files/wl.sh
# 14742: two displays on Plasma Wayland, installed service; where the pointer lands and what the picture shows
P=$W/out; V=${V:-1.4.6 nightly}
sess() { timeout 60 ssh $SSHO -p 2222 root@127.0.0.1 "systemd-run -q -M alice@.host --user --pipe --wait -p StandardInput=null -- bash -c $(printf %q "$1")" < /dev/null; }
fresh() { vm 'systemctl stop rustdesk; sleep 1; pkill -9 -x rustdesk; sed -i "/wayland-restore-token/d" /home/alice/.config/rustdesk/RustDesk_local.toml /root/.config/rustdesk/RustDesk_local.toml 2>/dev/null; systemctl start rustdesk; sleep 9' < /dev/null; }
dual() { PYTHONPATH=$W/pb timeout 220 python3 $F/dual.py "$@"; }
one() { # <version> <layout name> <picker choice> <steps>
  local n=k14-$1-$2-$3; fresh; for i in 1 2; do set -- "$1" "$2" "$3" "$4" $(grep "^OUT $i" $P/lay-$2.txt); sess_bg pat$i "env ${GDK:-GDK_BACKEND=wayland} python3 /usr/local/bin/pat2.py $i $7 $8"; done; sleep 2.5
  share_bg $([ $3 = all ] && echo --all || echo $3) 14; dual $n "login wait=30; $4; close" > $P/$n.out 2>&1; wait; echo "== $1 | $2 | shared: $3"; grep -E "LOGIN|PEERINFO|cursor_position|ended|Error|error" $P/$n.out | cut -c1-260; [ -s /tmp/share.txt ] && tail -1 /tmp/share.txt || echo "no dialog"; vm 'cat /tmp/pat1.log /tmp/pat2.log' > $P/$n.btn; python3 $F/judge.py $P/$n.out $P/$n.btn $P/lay-$2.txt; rlogs 'mouse resolution|Fixing|osition|rect|does not match|panic' 1 | tail -4; }
lay() { local n=$1; shift; sess "python3 /usr/local/bin/layout.py $(for a in "$@"; do printf '"%s" ' "$a"; done)" > $P/lay-$n.txt; echo "### layout $n: $*"; cat $P/lay-$n.txt; }
vm 'date +%s.%N'; date +%s.%N
