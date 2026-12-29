. $W/src/t/pre.sh; pair; uname -m; old 1.3.0 rustdesk-1.3.0-$ARCH.deb
for v in 1.3.0 nightly; do for m in map translate legacy; do echo "##### $v, $m mode"; host_run; conf ctl; c "mkdir -p ~/.config/rustdesk/peers; echo 'keyboard_mode = \"$m\"' > ~/.config/rustdesk/peers/$HIP.toml"; ctl_x 1280x900; bg openbox; sleep 1; connect $(bin $v) 25
WI=$(win); c "eval \$(xdotool getwindowgeometry --shell $WI); xdotool mousemove \$((X+WIDTH/2)) \$((Y+HEIGHT/2+60)); sleep 0.5; xdotool mousemove \$((X+WIDTH/2+9)) \$((Y+HEIGHT/2+64)); sleep 1"
hmark "t alone"; c 'xdotool key t; sleep 1'; hkeys
hmark "left button held, t pressed and released, button released"; c 'xdotool mousedown 1; sleep 0.6; xdotool keydown t; sleep 0.3; xdotool keyup t; sleep 0.6; xdotool mouseup 1; sleep 1'; hkeys
hmark "t held, click, t released"; c 'xdotool keydown t; sleep 0.3; xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.3; xdotool keyup t; sleep 1'; hkeys
hmark "button held, dragged, t"; c 'xdotool mousedown 1; sleep 0.3; xdotool mousemove_relative 15 5; sleep 0.3; xdotool key t; sleep 0.3; xdotool mousemove_relative 5 5; xdotool mouseup 1; sleep 1'; hkeys; done; shot keys-$v; done
