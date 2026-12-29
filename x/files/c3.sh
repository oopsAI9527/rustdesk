. files/lib.sh; get 1.2.3 0.x86_64.rpm; get nightly 0.x86_64.rpm
start fedora:38; docker exec box bash -c "dnf install -y libvdpau xorg-x11-server-Xvfb xterm dbus-daemon dbus-x11 procps-ng mesa-dri-drivers mesa-libEGL mesa-libGLES sudo xfwm4 xfconf xfce4-settings xdotool xclip xrandr xsetroot cpio libxdo gtk3 alsa-lib libva gstreamer1-plugins-base libayatana-appindicator-gtk3 >/tmp/dnf.log 2>&1; echo dnf=\$?; rpm -q xfwm4; grep -E 'box_|use_compos|easy_click' /usr/share/xfwm4/defaults; grep -rhE 'box_|use_compos|easy' /etc/xdg/xfce4 2>/dev/null"; r user
for V in 1.2.3 nightly; do echo "################ $V"; r rd /w/pkg/$V.rpm
for m in "true false" "true true" "false true"; do set -- $m; echo; echo "## $V xfwm4 use_compositing=$1 box_move=$2"
u x :87 -screen 0 1280x800x24 >/dev/null; docker exec -d -u u -e DISPLAY=:87 box bash -c 'export DBUS_SESSION_BUS_ADDRESS=$(cat /tmp/bus); xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s '$1'; xfconf-query -c xfwm4 -p /general/box_move -n -t bool -s '$2'; xfwm4 >/tmp/wm.log 2>&1'; sleep 3
ux "xterm -T first -geometry 60x15+100+150 -e sleep 1000"; sleep 1; ux ": > /tmp/t2; xterm -T second -geometry 60x20+600+300 -e bash -c 'while :; do cat >> /tmp/t2; done'"; sleep 1
ux "xterm -geometry 20x3+1000+20 -e bash -c 'while :; do date +%N; sleep 0.1; done'"; sleep 1
P=$(docker exec -u u -e DISPLAY=:87 box bash -c 'eval $(xdotool search --name "^first$" getwindowgeometry --shell); echo $((X+150)) $((Y-12))'); echo "  title bar at $P"
u server :87 | tail -2; py c3.py $V-$1-$2 $P; shot $V-$1-$2-host
docker exec -u u box bash -c 'echo "  threads of the server waiting on X:"; p=$(pgrep -xo rustdesk); for t in /proc/$p/task/*; do echo "$(cat $t/comm) $(cat $t/wchan 2>/dev/null)"; done | sort | uniq -c | sort -rn | head -12'; docker exec box pkill -x xfwm4; done; done
