. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-x86_64.deb nightly.deb; get 1.1.9 rustdesk-1.1.9.deb 1.1.9.deb
mkdir -p $W/py; cp $S/lib/rd.py $S/lib/message.proto $W/py/; (cd $W/py; protoc --python_out=. message.proto)
L='for w in $(xdotool search --class rustdesk) $(xdotool search --class kodi); do xwininfo -id $w | grep -q "Width: 10$" || echo "  $w $(xdotool getwindowname $w | cut -c1-20) $(xwininfo -id $w | grep -E "Map State" | tr -s " ") $(xprop -id $w _NET_WM_STATE | cut -d= -f2)"; done'
for v in 1.1.9 nightly; do echo "############ $v"; mk kod ubuntu:24.04; C=kod; H=kod; cr "$APT /pkg/$v.deb xvfb xfwm4 xfce4-panel xfce4-settings xfdesktop4 xterm xdotool wmctrl x11-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libpulse0 python3 kodi >/tmp/apt.log 2>&1; echo apt=\$?; tail -2 /tmp/apt.log; dpkg -l rustdesk | tail -1 | cut -c1-60; command -v rustdesk"; base kod :88
ctl_x 1280x800; bg xfsettingsd; bg xfwm4; bg xfce4-panel; bg xfdesktop; sleep 3; bg 'exec kodi --windowing=x11 -fs > /tmp/kodi.log 2>&1'; sleep 30
bg 'XDG_SESSION_TYPE=x11 exec rustdesk --server > /tmp/server.log 2>&1'; sleep 9; c 'tail -3 /tmp/server.log | cut -c1-200'
(cd $W/py; RD_HOST=$(ip kod) RD_PW=$PW timeout 90 python3 -c "
import rd; c=rd.Conn(); c.log_in(); print('login OK', flush=True); print(c.hold(60), c.frames); c.close()") &
sleep 10; shot kodi2-$v-connected; echo "-- just after the connection"; c "$L"; WC=$(c 'xdotool search --class rustdesk | while read w; do xwininfo -id $w | grep -q "Width: 10$" || echo $w; done | tail -1')
echo "-- opened from the task bar"; c "wmctrl -ia $WC; sleep 3"; shot kodi2-$v-open; c "$L"
echo "-- its minimise button"; c "eval \$(xdotool getwindowgeometry --shell $WC); echo \"  window \$X \$Y \$WIDTH \$HEIGHT\"; xdotool mousemove \$((X+WIDTH-41)) \$((Y+14)); sleep 1; xdotool click 1; sleep 3"; shot kodi2-$v-min; c "$L"; echo "-- a click on Kodi"; c 'xdotool mousemove 400 700 click 1; sleep 2'; shot kodi2-$v-click; c "$L"; wait; done
