. $W/src/t/pre.sh; pair i3-wm; for v in 1.2.0 1.2.3; do old $v rustdesk-$v-x86_64.deb; done
st() { sleep 3; c 'W=$(xdotool search --onlyvisible --name "Remote Desktop" | tail -1); echo "  $(xdotool getwindowgeometry $W | tail -1 | tr -s " ") $(xprop -id $W _NET_WM_STATE | cut -d= -f2)"'; }
clk() { c "xdotool mousemove $1 $2; sleep 1.2; xdotool click 1"; }
for v in nightly 1.2.3 1.2.0; do echo "##### $v"; host_run; conf ctl; ctl_x 1280x800; bg 'printf "font pango:mono 8\nbindsym Mod4+f fullscreen toggle\n" > /tmp/i3; exec i3 -c /tmp/i3'; sleep 2; connect $(bin $v) 25 >/dev/null; shot i3b-$v-0; st
case $v in nightly) F="630 45"; L="630 12";; 1.2.3) F="642 85"; L="630 12";; 1.2.0) F="545 54"; L="545 54";; esac
echo "-- full screen button"; clk $F; st; c 'xdotool mousemove 700 500'; sleep 4; shot i3b-$v-1; c 'xdotool mousemove 640 1; sleep 2'; shot i3b-$v-2
echo "-- the same button again at $L"; clk $L; st; shot i3b-$v-3
echo "-- super+f of i3, pointer outside the session is not possible in full screen; focus stays in the session"; c 'xdotool mousemove 700 500; sleep 0.5; xdotool key super+f'; st; shot i3b-$v-4; c 'xdotool key super+f'; st; done
