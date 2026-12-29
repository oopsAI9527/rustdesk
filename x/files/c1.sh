. files/lib.sh; get 1.2.3; get nightly
start ubuntu:24.04; docker exec -e DEBIAN_FRONTEND=noninteractive box bash -c "apt-get update -q >/dev/null; apt-get install -yq $UB xserver-xorg-core xserver-xorg-video-dummy python3 gdb > /tmp/apt.log 2>&1; echo apt=\$?"; r user
one() { # one <tag> <display>
  local t=$1 d=$2; docker exec box sh -c "sed -i 's/:[0-9]*\$/$d/' /tmp/sess"
  D=$d ux openbox; D=$d ux "xterm -geometry 90x30+20+20 -e bash -c 'cat > /tmp/typed'"; [ -n "$TWO" ] && D=$d.1 ux 'xsetroot -solid "#2266aa"; xterm -geometry 60x20+50+50'; D=$d.0 ux 'xsetroot -solid "#226622"'; sleep 2
  u server $d | tail -3; py c1.py $V-$t $d; docker exec box bash -c "grep -aE 'ERROR|panic|signal|rror' \$(ls -t /home/u/.local/share/logs/RustDesk/server/*.log | head -1) | grep -vE '21114|udit|refused|IPv6|SWITCH' | tail -4 | cut -c1-220; tail -3 /tmp/server.log | cut -c1-200"; }
xorg() { # xorg <screens> <xinerama>
  docker exec box bash -c "pkill -x Xvfb; pkill -x Xorg; pkill xterm; pkill openbox; sleep 1; rm -f /tmp/.X9*-lock; python3 /w/files/xorg.py $1 $2 > /tmp/xorg.conf"; docker exec -d box Xorg :90 -config /tmp/xorg.conf -logfile /tmp/Xorg.log -noreset -ac -sharevts vt7; sleep 4
  docker exec box bash -c 'grep -E "\(EE\)|Xinerama|RANDR|RandR|PanoramiX" /tmp/Xorg.log | head; DISPLAY=:90 xdpyinfo | grep -E "number of screens|dimensions|RANDR|XINERAMA|MIT-SHM"; DISPLAY=:90 xrandr --listmonitors; DISPLAY=:90 xrandr 2>&1 | head -4'; }
for V in 1.2.3 nightly; do echo "################ $V"; r rd /w/pkg/$V.deb
echo; echo "## $V: Xvfb, one screen"; docker exec box pkill -x Xorg; u x :87 -screen 0 1280x800x24 >/dev/null; one xvfb-single :87
echo; echo "## $V: Xvfb without RandR"; u x :87 -screen 0 1280x800x24 -extension RANDR >/dev/null; one norandr :87
echo; echo "## $V: Xvfb :100"; u x :100 -screen 0 1280x800x24 >/dev/null; one display100 :100
echo; echo "## $V: Xorg, one screen"; xorg 1 0; one xorg-single :90
echo; echo "## $V: Xorg, two X screens, Xinerama 0"; xorg 2 0; TWO=1 one xorg-two :90
echo; echo "## $V: Xorg, two X screens, Xinerama 1"; xorg 2 1; one xorg-xinerama :90
if [ $V = nightly ]; then echo "# where it ends"; docker exec -d -u u -e DISPLAY=:90 box bash -c 'export XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=$(cat /tmp/bus) XDG_SESSION_TYPE=x11 LIBGL_ALWAYS_SOFTWARE=1; pkill -x rustdesk; sleep 1; cd ~; gdb -batch -ex "handle SIGPIPE nostop noprint pass" -ex run -ex bt --args /usr/share/rustdesk/rustdesk --server > /tmp/gdb.log 2>&1'; sleep 40; py c1.py gdb :90; sleep 15; docker exec box bash -c 'grep -A14 -E "SIG(SEGV|ABRT)" /tmp/gdb.log | cut -c1-200'; fi
done
