. files/lib.sh; cp ../nightly.deb pkg/nightly.deb; mkdir -p libs; cp -r ../libs/* libs/
DEPS="libvpx9 libaom3 libyuv0 libopus0 libpulse0"
start ubuntu:24.04; docker exec -e DEBIAN_FRONTEND=noninteractive box bash -c "apt-get update -q >/dev/null; apt-get install -yq $UB $DEPS xserver-xorg-core xserver-xorg-video-dummy python3 gdb > /tmp/apt.log 2>&1; echo apt=\$?"; r user
swap() { [ $1 = nightly ] || docker exec box bash -c 'L=$(readlink -f /usr/share/rustdesk/lib/librustdesk.so); cp /w/libs/'$1'.so $L; ldd $L | grep "not found"; sha256sum $L | cut -c1-16'; }
xorg() { docker exec box bash -c "pkill -x Xvfb; pkill -x Xorg; pkill xterm; pkill openbox; sleep 1; rm -f /tmp/.X9*-lock; python3 /w/files/xorg.py $1 $2 > /tmp/xorg.conf"; docker exec -d box Xorg :90 -config /tmp/xorg.conf -logfile /tmp/Xorg.log -noreset -ac -sharevts vt7; sleep 4
  docker exec box bash -c 'DISPLAY=:90 xdpyinfo | grep -E "number of screens|dimensions|RANDR|XINERAMA|MIT-SHM"; DISPLAY=:90 xrandr --listmonitors 2>&1 | head -4'; }
one() { local t=$1 d=$2; docker exec box sh -c "sed -i 's/:[0-9]*\$/$d/' /tmp/sess; rm -f /tmp/typed*"
  D=$d ux openbox; D=$d ux 'xsetroot -solid "#226622"'; D=$d ux "xterm -geometry 60x20+20+60 -e bash -c 'cat > /tmp/typed'"; [ -n "$3" ] && D=$d ux "xterm -geometry 60x20+$(( $3 - 200 ))+60 -e bash -c 'cat > /tmp/typed2'"; sleep 2
  u server $d | tail -1; py c7325.py $V-$t $d $3; docker exec box bash -c "grep -ahE 'panic|ot signal|ERROR' \$(ls -t /home/u/.local/share/logs/RustDesk/server/*.log | head -1) | grep -vE '21116|udit|refused|IPv6' | tail -3 | cut -c1-200"; }
for V in nightly randr; do echo "################ $V"; r rd /w/pkg/nightly.deb; swap $V
echo "## $V: Xvfb without RandR"; u x :87 -screen 0 1280x800x24 -extension RANDR >/dev/null; one norandr :87
echo "## $V: Xorg, two X screens, Xinerama 1"; xorg 2 1; one xinerama :90 1600
echo "## $V: Xorg, two X screens, Xinerama 0"; xorg 2 0; one two :90
echo "## $V: Xorg, one screen"; xorg 1 0; one single :90
echo "## $V: Xvfb"; docker exec box pkill -x Xorg; u x :87 -screen 0 1280x800x24 >/dev/null; one xvfb :87; done
