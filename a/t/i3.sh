. $W/src/t/pre.sh; pair i3-wm; for v in 1.2.0 1.2.3; do old $v rustdesk-$v-x86_64.deb; done
L='for w in $(xdotool search --onlyvisible --name .); do echo "$(xdotool getwindowname $w) $(xdotool getwindowgeometry $w | tail -2 | tr -s " \n" " ") $(xprop -id $w _NET_WM_STATE | cut -d= -f2)"; done'
for v in nightly 1.2.3 1.2.0; do echo "##### $v"; host_run; conf ctl; ctl_x 1280x800; bg 'printf "font pango:mono 8\nbindsym Mod4+f fullscreen toggle\n" > /tmp/i3; exec i3 -c /tmp/i3'; sleep 2; connect $(bin $v) 25; shot i3-$v-0
WI=$(win); clickmid() { c "eval \$(xdotool getwindowgeometry --shell $WI); xdotool mousemove \$((X+WIDTH/2+${1:-0})) \$((Y+${2:-45})); sleep 1; xdotool click 1; sleep 4"; }
echo "-- full screen from the toolbar"; clickmid 0 45; c "$L"; shot i3-$v-1full
echo "-- leave from the toolbar"; c 'xdotool mousemove 640 400; sleep 1; xdotool mousemove 640 2; sleep 2'; shot i3-$v-2top; clickmid 0 17; c "$L"; shot i3-$v-3left
echo "-- i3's own full screen key, twice"; c 'xdotool mousemove 700 500'; c 'xdotool key super+f; sleep 3'; c "$L"; shot i3-$v-4wmfull; c 'xdotool key super+f; sleep 3'; c "$L"; hkeys; done
echo "##### nightly with keyboard shortcuts on"; host_run; conf ctl; grep -rn . /dev/null; c 'grep -c . ~/.config/rustdesk/RustDesk_local.toml'
