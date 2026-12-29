. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-x86_64.deb nightly.deb
mk kod ubuntu:24.04; C=kod; H=kod; cr "$APT /pkg/nightly.deb xvfb xfwm4 xfce4-panel xfce4-settings xfdesktop4 xterm xdotool wmctrl x11-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 kodi >/tmp/apt.log 2>&1; echo apt=\$?; dpkg -l kodi | tail -1 | cut -c1-80"; base kod :88
ctl_x 1280x800; bg xfsettingsd; bg xfwm4; bg xfce4-panel; bg xfdesktop; sleep 3; bg 'exec kodi --windowing=x11 -fs > /tmp/kodi.log 2>&1'; sleep 30; shot kodi
bg 'XDG_SESSION_TYPE=x11 exec rustdesk --server > /tmp/server.log 2>&1'; sleep 7
mkdir -p $W/py; cp $S/lib/rd.py $S/lib/message.proto $W/py/; (cd $W/py; protoc --python_out=. message.proto)
(cd $W/py; RD_HOST=$(ip kod) RD_PW=$PW timeout 90 python3 -c "
import rd; c=rd.Conn(); c.log_in(); print('login OK', flush=True); print(c.hold(70), c.frames); c.close()") &
sleep 12; shot kodi-cm; L='for w in $(xdotool search --class rustdesk); do echo "$w $(xdotool getwindowname $w) $(xwininfo -id $w | grep -E "Map State|Width|Height|Absolute" | tr -s " \n" " ") $(xprop -id $w _NET_WM_STATE | cut -d= -f2)"; done; wmctrl -l'; c "$L"
echo "#### its minimise button"; c 'W=$(xdotool search --onlyvisible --class rustdesk | tail -1); eval $(xdotool getwindowgeometry --shell $W); xdotool mousemove $((X+WIDTH-46)) $((Y+15)); sleep 1; xdotool click 1; sleep 3'; shot kodi-cm-min; c "$L"
echo "#### a click on Kodi with the window open"; c 'W=$(xdotool search --class rustdesk | tail -1); wmctrl -ia $W; sleep 2'; shot kodi-cm-back; c 'xdotool mousemove 60 700 click 1; sleep 2'; shot kodi-cm-click; c "$L"; wait
