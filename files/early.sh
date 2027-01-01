# early <tag> <0|1>: fresh boot, alice logs in with the computer's keyboard; 1 = a protocol client polls and connects as early as it can; 0 = nobody connects
diag() {
  vmsh <<'X'
echo "-- compositor"; journalctl -b --no-pager -o short-precise _UID=1000 | grep -viE "systemd\[|dbus-daemon|watcher" | grep -iE "comp|drm|master|session|panick|error|fail|kms" | head -${1:-40} | cut -c1-260
echo "-- kernel"; dmesg | grep -iE "drm|master|virtio_gpu" | tail -8
echo "-- who holds the card"; for p in $(fuser /dev/dri/card* 2>/dev/null); do echo "$p $(ps -o user=,args= -p $p | cut -c1-90)"; done; cat /sys/kernel/debug/dri/*/clients 2>/dev/null | head -20
cat /sys/kernel/debug/dri/*/state 2>/dev/null | grep -E "crtc|fb=|active=|enable=|plane\[" | head -12
X
}
early() {
  echo "##### $1 early=$2"; vmreboot ${BOOT:-30}; watcher
  [ $2 = 1 ] && { ( ctl early-$1 75 > $W/early.txt 2>&1 ) & sleep 14; }
  echo "login at $(date -u +%T)"; for k in $QPRE; do mon "sendkey $k"; sleep 2; done; type_ $OSPW; mon "sendkey ret"; sleep 45
  shot $1-guest; state | grep -v "Name=root"; echo "-- processes"; vm 'tail -8 /root/watch.log'
  [ $2 = 1 ] && { wait; echo "-- client"; cat $W/early.txt; for i in $(ls /tmp/early-$1*.png out/early-$1*.png 2>/dev/null); do cp $i $O/ 2>/dev/null; done; }
  diag
}
