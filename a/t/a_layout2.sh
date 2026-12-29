. $W/src/t/pre.sh; pair; hr 'dpkg -l xkb-data | tail -1 | cut -c1-50'
st() { h 'XT=$(xinput list | grep "XTEST keyboard" | grep -oE "id=[0-9]+" | cut -d= -f2); echo "  layout $(setxkbmap -query | awk "/layout/{print \$2}"); key 47 on the core keyboard $(xmodmap -pke 2>/dev/null | awk "\$2==47{print \$4}"), on the XTEST keyboard $(xkbcomp -i $XT :87 - 2>/dev/null | grep -A3 "key <AC10>" | grep -oE "\[[^]]*\]" | head -1)"'; }
hr "$APT xinput x11-xkb-utils x11-xserver-utils >/dev/null 2>&1; true"
lk() { h 'for k in 47 48 52 29 20; do xdotool key $k; sleep 0.2; done; sleep 0.3; xdotool key 36; sleep 0.5; tail -1 /tmp/typed'; }
rk() { c "eval \$(xdotool getwindowgeometry --shell $(win)); xdotool mousemove \$((X+WIDTH/2-150)) \$((Y+HEIGHT/2)); sleep 0.5; xdotool mousemove \$((X+WIDTH/2-140)) \$((Y+HEIGHT/2+4)); sleep 1; for k in 47 48 52 29 20; do xdotool key \$k; sleep 0.25; done; xdotool key 36; sleep 1.5"; h 'tail -1 /tmp/typed'; }
for m in map translate; do for case in "de on every device" "de on the core keyboard, us on the XTEST device"; do echo "##### $m mode, host: $case"; host_run de; st; [ "${case#*XTEST}" != "$case" ] && { h 'XT=$(xinput list | grep "XTEST keyboard" | grep -oE "id=[0-9]+" | cut -d= -f2); setxkbmap -device $XT us'; echo "  after giving the XTEST device us:"; st; }
echo "  xdotool on the host itself types: $(lk)"
conf ctl; c "mkdir -p ~/.config/rustdesk/peers; echo 'keyboard_mode = \"$m\"' > ~/.config/rustdesk/peers/$HIP.toml"; ctl_x 1280x900; c 'setxkbmap de'; bg openbox; sleep 1; connect /usr/bin/rustdesk 24 >/dev/null; c 'grep -h keyboard_mode ~/.config/rustdesk/peers/*.toml; ls ~/.config/rustdesk/peers'; st
echo "  the RustDesk session types:       $(rk)"; st; h 'setxkbmap de'; echo "  after 'setxkbmap de' on the host: $(rk)"; st; done; done
