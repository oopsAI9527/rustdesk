. files/early.sh
for i in 1 2; do
  echo "##### p$i early=1"; vmreboot 30; watcher; vmcp files/mwatch.sh root@$G:/root/; vm 'rm -f /root/master.log; systemctl start sys-kernel-debug.mount; systemd-run -q --collect --unit=mw bash /root/mwatch.sh; command -v strace >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -yq strace >/dev/null 2>&1; rm -f /root/st.log; systemd-run -q --collect --unit=st strace -f -tt -s 80 -e trace=openat,open,ioctl,close,dup,fcntl,clone3,prctl,capset -o /root/st.log -p $(systemctl show -p MainPID --value rustdesk)'
  ( ctl p$i 50 > $W/early.txt 2>&1 ) & sleep 14; echo "login at $(date -u +%T)"; type_ $OSPW; mon "sendkey ret"; sleep 30; shot p$i-guest; wait; cat $W/early.txt
  vm 'systemctl stop st mw; cat /root/watch.log | tail -5; echo "-- master"; cat /root/master.log; echo "-- strace"; grep -nE "dev/dri|SETMASTER|DROP_MASTER|SET_MASTER|DROPMASTER|0x641e|0x641f|0x1e|0x1f|capset" /root/st.log | tail -60 | cut -c1-170; ls -l /root/st.log; for f in /root/.local/share/logs/RustDesk/service/*CURRENT.log /root/.local/share/logs/RustDesk/*/*CURRENT.log; do echo "== $f"; grep -iE "drm" $f | tail -25 | cut -c1-220; done 2>/dev/null | head -70'
done
