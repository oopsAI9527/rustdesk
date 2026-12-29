# sourced by every cmd/*/*.sh; $W is the work dir on the runner
S=$W/src; O=$W/out; ARCH=$(uname -m); mkdir -p $W/pkg $O
[ -f $W/pw ] || openssl rand -hex 8 > $W/pw; PW=$(cat $W/pw)
c()  { docker exec -u u -e DISPLAY=:88 -e LIBGL_ALWAYS_SOFTWARE=1 -e XDG_RUNTIME_DIR=/run/user/1777 -e PW=$PW ${ENVS:-} ${C:-ctl} bash -c "[ -f /tmp/bus ] && export DBUS_SESSION_BUS_ADDRESS=\$(cat /tmp/bus); $1"; }
cr() { docker exec -u root -e PW=$PW ${C:-ctl} bash -c "$1"; }
h()  { docker exec -u u -e DISPLAY=:87 -e LIBGL_ALWAYS_SOFTWARE=1 -e XDG_RUNTIME_DIR=/run/user/1777 -e XDG_SESSION_TYPE=x11 -e PW=$PW ${H:-hst} bash -c "[ -f /tmp/bus ] && export DBUS_SESSION_BUS_ADDRESS=\$(cat /tmp/bus); $1"; }
hr() { docker exec -u root ${H:-hst} bash -c "$1"; }
ip() { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $1; }
mk() { docker rm -f $1 >/dev/null 2>&1; docker run -d --name $1 --hostname $1 --init --cap-add SYS_PTRACE --cap-add SYS_NICE --security-opt seccomp=unconfined --shm-size 1g -v $S:/w:ro -v $W/pkg:/pkg:ro ${MKARGS:-} $2 sleep infinity >/dev/null && echo "$1 up ($2)"; }
shot() { docker cp ${C:-ctl}:/fb/Xvfb_screen0 /tmp/s.xwd >/dev/null 2>&1 && convert xwd:/tmp/s.xwd $O/$1.png && echo "shot $1 $(identify -format '%wx%h %k colours' $O/$1.png)"; }
hshot() { docker cp ${H:-hst}:/fb/Xvfb_screen0 /tmp/hs.xwd >/dev/null 2>&1 && convert xwd:/tmp/hs.xwd $O/$1.png && echo "host shot $1 $(identify -format '%wx%h %k colours' $O/$1.png)"; }
runner_tools() { sudo apt-get update -q >/dev/null; sudo DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends imagemagick python3-protobuf protobuf-compiler ffmpeg "$@" >/dev/null 2>&1; }
get() { # get <release> <asset> <name>
  [ -f $W/pkg/$3 ] || curl -fsSLo $W/pkg/$3 https://github.com/rustdesk/rustdesk/releases/download/$1/$2; ls -l $W/pkg/$3 | awk '{print $5,$9}'; sha256sum $W/pkg/$3 | cut -c1-16; }
APT='export DEBIAN_FRONTEND=noninteractive; apt-get update -q >/dev/null; apt-get install -yq'
base() { # base <container>: the user, the fake logind and the settings
  docker exec -u root -e PW=$PW $1 bash -c 'id u >/dev/null 2>&1 || useradd -m -u 1777 -s /bin/bash u
[ -f /usr/bin/loginctl ] && mv /usr/bin/loginctl /usr/bin/loginctl.orig; cp /w/lib/loginctl /usr/bin/loginctl; chmod +x /usr/bin/loginctl; echo "c2 1777 u x11 '$2'" > /tmp/sess; chmod 666 /tmp/sess
mkdir -p /fb /run/user/1777; chown u /fb /run/user/1777; chmod 700 /run/user/1777'; conf $1; }
conf() { docker exec -u u -e PW=$PW $1 bash -c 'mkdir -p ~/.config/rustdesk; cd ~/.config/rustdesk; rm -rf ./*; printf "password = \"%s\"\n" "$PW" > RustDesk.toml
printf "[options]\ndirect-server = \"Y\"\ncustom-rendezvous-server = \"127.0.0.1:1\"\nallow-auto-update = \"N\"\nverification-method = \"use-permanent-password\"\n" > RustDesk2.toml
printf "[options]\nenable-check-update = \"N\"\nlang = \"%s\"\n" "'${LANGID:-en}'" > RustDesk_local.toml'; }
host_up() { # host container h: ubuntu 24.04 with the nightly
  mk hst ubuntu:24.04; hr "$APT /pkg/nightly.deb xvfb openbox xterm xinput xdotool x11-xkb-utils x11-xserver-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 xclip >/tmp/apt.log 2>&1; echo host-apt=\$?"; base hst :87; }
host_run() { # host_run [layout]: X, a terminal that keeps what is typed, a raw key log, the server
  hr 'pkill -x rustdesk; pkill -x xterm; pkill -x openbox; pkill -x Xvfb; sleep 1; rm -f /tmp/.X87-lock; true'
  h "setsid Xvfb :87 -screen 0 ${HRES:-1024x768}x24 -fbdir /fb >/tmp/x.log 2>&1 </dev/null & sleep 2; dbus-daemon --session --fork --print-address > /tmp/bus"
  h "setxkbmap ${1:-us}; setsid openbox >/dev/null 2>&1 </dev/null & sleep 1; : > /tmp/typed; setsid xterm -geometry 80x20+100+200 -e bash -c 'cat > /tmp/typed' >/dev/null 2>&1 </dev/null & sleep 1; setsid stdbuf -oL xinput test-xi2 --root > /tmp/xi 2>/dev/null </dev/null & sleep 1; setsid rustdesk --server >/tmp/server.log 2>&1 </dev/null & sleep 6; pgrep rustdesk >/dev/null || echo NO-SERVER"; HIP=$(ip hst); echo $HIP > $W/hip; }
hmark() { h "echo \"== $1\" >> /tmp/xi"; }
hkeys() { # raw keys on the host since the last mark: +code -code
  h "tac /tmp/xi | sed '/^== /q' | tac | awk '/^== /{print} /EVENT type 13/{p=\"+\"} /EVENT type 14/{p=\"-\"} /EVENT type 15/{p=\"B+\"} /EVENT type 16/{p=\"B-\"} /^ +detail:/{if(p!=\"\"){printf \"%s%s \",p,\$2; p=\"\"}} /EVENT/&&!/type 1[3456]/{p=\"\"} END{print \"\"}'"; }
ctl_x() { # ctl_x <WxH>: the controller's X server
  cr 'pkill -x rustdesk; pkill -x Xvfb; sleep 1; rm -f /tmp/.X88-lock /tmp/bus; true'
  c "setsid Xvfb :88 -screen 0 ${1:-1280x800}x24 -fbdir /fb >/tmp/x.log 2>&1 </dev/null & sleep 2; dbus-daemon --session --fork --print-address > /tmp/bus; :"; }
bg() { docker exec -d -u u -e DISPLAY=:88 -e LIBGL_ALWAYS_SOFTWARE=1 -e XDG_RUNTIME_DIR=/run/user/1777 ${ENVS:-} ${C:-ctl} bash -c "[ -f /tmp/bus ] && export DBUS_SESSION_BUS_ADDRESS=\$(cat /tmp/bus); $1"; }
connect() { # connect <rustdesk binary>
  bg "exec $1 --connect $(cat $W/hip) --password $PW > /tmp/ui.log 2>&1"; sleep ${2:-20}; case $1 in */1.2.0/*|*/1.1.9/*) c "xdotool type --delay 60 \$PW; sleep 0.5; xdotool key Return"; sleep 8;; esac; c 'for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do echo "$w $(xdotool getwindowname $w) $(xdotool getwindowgeometry $w | tail -2 | tr -s " \n" " ")"; done'; }
old() { # old <version> <asset>: unpacked to /old/<version> in the controller
  get $1 $2 $1.deb; cr "mkdir -p /old/$1; dpkg-deb -x /pkg/$1.deb /old/$1; find /old/$1 -name rustdesk -type f -perm -u+x; ldd \$(find /old/$1 -name librustdesk.so) \$(find /old/$1 -name rustdesk -type f -perm -u+x) 2>/dev/null | grep 'not found' | grep -v flutter | sort -u"; }
