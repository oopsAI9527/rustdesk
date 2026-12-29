. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb xterm xinput xdotool x11-utils x11-xkb-utils x11-xserver-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core kwin-x11 xfwm4 fcitx5 xclip >/tmp/apt.log 2>&1; echo apt=\$?"; base ctl :88; old 1.2.0 rustdesk-1.2.0-$ARCH.deb
mkdir -p $W/py; cp $S/lib/{rd,fakehost}.py $S/lib/message.proto $W/py/; cd $W/py; protoc --python_out=. message.proto; ffmpeg -loglevel error -f lavfi -i testsrc=size=1024x768:rate=1 -frames:v 1 -c:v libvpx -b:v 2M -y k.ivf; ls -l k.ivf
docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}' > $W/hip; K=$W/py/keys.txt; : > $K
FAKE_VERSION=1.5.5 python3 fakehost.py $K k.ivf & sleep 2
last() { sleep 1; tac $K | sed '/^== /q' | tac | sed 's/chr=//; s/ \[\]//' | awk '/^==/{print;next} /^key/{printf "%s ", $0; if (++i%4==0) print ""} END{print ""}'; }
say() { echo "== $1" >> $K; }
for v in 1.2.0 nightly; do for wm in "xfwm4 --compositor=off" "kwin_x11"; do echo "##### $v on ${wm%% *}"; conf ctl; ctl_x 1280x900; bg "exec $wm"; bg 'exec fcitx5'; sleep 3; bg 'exec xterm -geometry 60x10+700+600'; sleep 1; connect $(bin $v) 25; shot win-$v-${wm%% *}
WI=$(win); in="eval \$(xdotool getwindowgeometry --shell $WI); xdotool windowactivate $WI; sleep 0.5; xdotool mousemove \$((X+WIDTH/2)) \$((Y+HEIGHT/2)); sleep 0.4; xdotool mousemove \$((X+WIDTH/2+7)) \$((Y+HEIGHT/2+5)); sleep 1"
c "$in"; say "hello word (#4173), expected scancodes 35 18 38 38 24 57 17 24 19 32"; c 'for k in h e l l o space w o r d; do xdotool key $k; sleep 0.12; done'; last
say "d after Ctrl+C, Ctrl+V and Alt+Tab on the controller and back (#4915), expected 32 last"; c "xdotool key ctrl+c; sleep 0.2; xdotool key ctrl+v; sleep 0.2; xdotool mousemove 1200 880; sleep 0.6; xdotool key ctrl+c; xdotool key alt+Tab; sleep 0.6; xdotool key ctrl+v; xdotool key alt+Tab; sleep 0.6; $in; xdotool key d; sleep 0.3"; last
say "Alt+Tab pressed inside the session, then d"; c "xdotool keydown alt; sleep 0.1; xdotool key Tab; sleep 0.2; xdotool keyup alt; sleep 0.4; $in; xdotool key d"; last
say "leave the window with Alt held, release outside, come back, d"; c "xdotool keydown alt; sleep 0.2; xdotool mousemove 1200 880; sleep 0.8; xdotool keyup alt; sleep 0.3; $in; xdotool key d"; last
say "30 rounds of leave, Ctrl+C, Alt+Tab, return, d"; c "for i in \$(seq 30); do xdotool mousemove 1200 880; sleep 0.25; xdotool key ctrl+c; xdotool key alt+Tab; sleep 0.15; xdotool key alt+Tab; sleep 0.15; $in; xdotool key d; sleep 0.15; done"; sleep 1; tac $K | sed '/^== /q' | grep '^key' | sort | uniq -c | sort -rn | head -20; done; done; cp $K $O/; kill %1
