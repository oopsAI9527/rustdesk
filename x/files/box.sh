#!/bin/bash
# box.sh <stage> ...
D=/usr/share/rustdesk; [ -d /usr/lib/rustdesk ] && [ -x /usr/lib/rustdesk/rustdesk ] && D=/usr/lib/rustdesk
case $1 in
rd) # root: put the release $2 in place
  pkill -9 -x rustdesk; rm -rf /usr/share/rustdesk /usr/lib/rustdesk /usr/bin/rustdesk /tmp/x; mkdir /tmp/x
  case $2 in *.rpm) (cd /tmp/x && rpm2cpio $2 | cpio -idm 2>/dev/null) ;; *) dpkg-deb -x $2 /tmp/x ;; esac
  cp -a /tmp/x/usr/. /usr/; [ -x /usr/lib/rustdesk/rustdesk ] && ln -sf /usr/lib/rustdesk/rustdesk /usr/bin/rustdesk || { [ -x /usr/share/rustdesk/rustdesk ] && ln -sf /usr/share/rustdesk/rustdesk /usr/bin/rustdesk; }
  ls -l /usr/bin/rustdesk; ldd $(ls /usr/share/rustdesk/lib/librustdesk.so /usr/lib/rustdesk/lib/librustdesk.so 2>/dev/null) | grep "not found" ;;
user) # root
  id u >/dev/null 2>&1 || useradd -m -u 1777 -s /bin/bash u
  cp /w/files/loginctl /usr/bin/loginctl; chmod +x /usr/bin/loginctl; echo "c2 $(id -u u) u x11 ${2:-:87}" > /tmp/sess; chmod 666 /tmp/sess
  for h in /home/u /root; do mkdir -p $h/.config/rustdesk
    printf "password = '%s'\n" "$RD_PW" > $h/.config/rustdesk/RustDesk.toml
    printf "[options]\ndirect-server = 'Y'\ncustom-rendezvous-server = '127.0.0.1'\nallow-auto-update = 'N'\nverification-method = 'use-permanent-password'\n" > $h/.config/rustdesk/RustDesk2.toml; done
  chown -R u /home/u; mkdir -p /fb /run/user/$(id -u u); chown u /fb /run/user/$(id -u u); chmod 700 /run/user/$(id -u u) ;;
x) # u: x <display> <xvfb args>
  d=$2; shift 2; pkill -x Xvfb; pkill -x xterm; pkill -x openbox; sleep 1; rm -f /tmp/.X${d#:}-lock /tmp/.X11-unix/X${d#:} /fb/*
  setsid Xvfb $d "$@" -fbdir /fb >/tmp/xvfb.log 2>&1 </dev/null & sleep 3; cat /tmp/xvfb.log | head -3
  [ -f /tmp/bus ] && kill -0 $(cat /tmp/buspid) 2>/dev/null || dbus-daemon --session --fork --print-address=3 --print-pid=4 3>/tmp/bus 4>/tmp/buspid ;;
server) # u: server <display>
  export DISPLAY=$2 XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=$(cat /tmp/bus) XDG_SESSION_TYPE=x11 LIBGL_ALWAYS_SOFTWARE=1
  pkill -x rustdesk; sleep 1; cd ~; setsid rustdesk --server >/tmp/server.log 2>&1 </dev/null & sleep ${3:-7}; pgrep -x rustdesk | tr '\n' ' '; pgrep -af rustdesk | grep -v box.sh | cut -c1-100 ;;
logs) tail -${2:-15} /tmp/server.log | cut -c1-240; for f in $(find /home/u/.local/share/logs -name '*.log' 2>/dev/null); do echo "== $f"; grep -aE "ERROR|WARN|panic|Failed|rror" $f | grep -vE "21116|heartbeat|audit|STUN|hwcodec|cuda|Audit" | tail -8 | cut -c1-240; done ;;
esac
