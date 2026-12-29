. $W/src/t/pre.sh; HRES=1440x900; pair wmctrl fonts-dejavu-core; for v in 1.2.0 1.2.3; do old $v rustdesk-$v-$ARCH.deb; done
# the case of #3020: the host's screen is as big as the controller's physical screen, the session is full screen, "Original"
cmp() { python3 - $O/$1.png $O/$2.png <<'P'
import subprocess, sys
def load(p): return subprocess.check_output(['convert', p, '-colorspace', 'gray', '-depth', '8', 'gray:-'])
A, B = load(sys.argv[1]), load(sys.argv[2]); w, h = 1440, 900
bad = [(x, y) for y in range(60, h) for x in range(w) if abs(A[y*w+x] - B[y*w+x]) > 40]
print(f'  same size {len(A) == len(B)}; pixels that differ by more than 40 below the toolbar: {len(bad)} of {w*(h-60)}', bad[:3])
P
}
h 'xterm -version'; for v in nightly 1.2.3 1.2.0; do B=$(bin $v); for s in 1 2; do echo "##### $v, window scale $s"; host_run; h 'setsid xterm -geometry 60x18+800+500 -e bash -c "for i in \$(seq 17); do echo \"line \$i: The quick brown fox jumps over it\"; done; read" >/dev/null 2>&1 </dev/null & sleep 1; xdotool mousemove 1430 30'
conf ctl; c "mkdir -p ~/.config/rustdesk/peers; echo 'view_style = \"original\"' > ~/.config/rustdesk/peers/$HIP.toml"; ctl_x 1440x900; bg openbox; ENVS="-e GDK_SCALE=$s"; connect $B 28; ENVS=
case $v in nightly) dx=-10; y=45;; 1.2.3) dx=2; y=85;; 1.2.0) dx=-95; y=54;; esac
c "W=\$(xdotool search --onlyvisible --name 'Remote Desktop' | tail -1); eval \$(xdotool getwindowgeometry --shell \$W); xdotool mousemove \$((X+WIDTH/2+$dx*$s)) \$((Y+$y*$s)); sleep 1.2; xdotool click 1; sleep 5; xdotool mousemove 1430 30; sleep 5; echo \"  \$(xdotool getwindowgeometry \$W | tail -1) \$(xprop -id \$W _NET_WM_STATE | cut -d= -f2)\""; shot sc2-$v-$s; hshot sc2-$v-$s-host; cmp sc2-$v-$s-host sc2-$v-$s; done; done
