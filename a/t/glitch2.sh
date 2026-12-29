. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb; get 1.2.6 rustdesk-1.2.6-$ARCH.deb 1.2.6.deb
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb xterm xdotool x11-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 openbox >/tmp/apt.log 2>&1; echo c-apt=\$?"; base ctl :88
for v in 1.2.6 nightly; do echo "############ host: Mint 22, RustDesk $v"
mk hst linuxmintd/mint22-amd64; hr "$APT /pkg/$v.deb xvfb openbox xterm xinput xdotool x11-xkb-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libpulse0 libvdpau1 fonts-dejavu-core >/tmp/apt.log 2>&1; echo apt=\$?; grep PRETTY /etc/os-release; dpkg -l rustdesk | tail -1 | cut -c1-60"; base hst :87; host_run
h 'pkill xterm; sleep 1; setsid xterm -fa "DejaVu Sans Mono" -fs 10 -geometry 120x44+5+5 -e bash -c "for i in \$(seq 700); do printf \"%04d The quick brown fox jumps over the lazy dog 0123456789 \" \$i; echo \$RANDOM; sleep 0.05; done; read" >/dev/null 2>&1 </dev/null &'
for cd in vp8 vp9 av1; do conf ctl; c "mkdir -p ~/.config/rustdesk/peers; printf 'view_style = \"original\"\n[options]\ncodec-preference = \"$cd\"\n' > ~/.config/rustdesk/peers/$HIP.toml"; ctl_x 1400x1000; bg openbox; connect /usr/bin/rustdesk 18; c "W=\$(xdotool search --onlyvisible --name 'Remote Desktop' | tail -1); xdotool windowmove \$W 0 0 windowsize \$W 1400 1000; xdotool mousemove 1390 990"; sleep 5; shot glitch-$v-$cd-moving; h 'pkill -STOP -f "[s]eq 700"; pkill -STOP xterm'; sleep 8; shot glitch-$v-$cd-still; hshot glitch-$v-$cd-host
python3 - $O/glitch-$v-$cd-host.png $O/glitch-$v-$cd-still.png <<'P'
import subprocess, sys
def load(p):
    w, h = map(int, subprocess.check_output(['identify', '-format', '%w %h', p]).split()); return w, h, subprocess.check_output(['convert', p, '-colorspace', 'gray', '-depth', '8', 'gray:-'])
hw, hh, H = load(sys.argv[1]); cw, ch, C = load(sys.argv[2])
best = None
for oy in range(0, ch - hh + 1):
    for ox in range(0, cw - hw + 1):
        s = sum(abs(H[y * hw + x] - C[(y + oy) * cw + x + ox]) for y in range(100, 700, 61) for x in range(20, 900, 53))
        if best is None or s < best[0]: best = (s, ox, oy)
s, ox, oy = best; bad = sum(abs(H[y * hw + x] - C[(y + oy) * cw + x + ox]) > 90 for y in range(hh) for x in range(hw))
print(f'picture at +{ox}+{oy}; pixels off by more than 90 of 255: {bad} of {hw * hh}')
P
h 'pkill -CONT xterm; pkill -CONT -f "[s]eq 700"'; cr 'pkill -x rustdesk; true'; done; echo "-- the server is stopped and started 5 times, the client reconnects"; for i in 1 2 3 4 5; do h 'pkill -x rustdesk; sleep 1; setsid rustdesk --server >/tmp/server.log 2>&1 </dev/null & sleep 5'; mkdir -p $W/py; cp $S/lib/rd.py $S/lib/message.proto $W/py/; (cd $W/py; [ -f message_pb2.py ] || protoc --python_out=. message.proto; RD_HOST=$HIP RD_PW=$PW timeout 40 python3 -c "
import rd; c=rd.Conn(); c.log_in(); r=c.hold(6); print('login OK, ended:', r, 'frames:', c.frames); c.close()"); done; done
