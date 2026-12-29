. files/lib.sh; get 1.2.2; get nightly
start debian:11; docker exec -e DEBIAN_FRONTEND=noninteractive box bash -c "printf 'deb http://archive.debian.org/debian bullseye main\n' > /etc/apt/sources.list; apt-get -o Acquire::Check-Valid-Until=false update -q 2>&1 | tail -1; apt-get install -yq ${UB/libasound2t64/libasound2} pulseaudio pulseaudio-utils sox > /tmp/apt.log 2>&1; echo apt=\$?; grep -E '^(E|Err)' /tmp/apt.log | head -3"
docker exec box which Xvfb >/dev/null || { docker exec -e DEBIAN_FRONTEND=noninteractive box bash -c "printf 'deb http://deb.debian.org/debian bullseye main\ndeb http://deb.debian.org/debian-security bullseye-security main\n' > /etc/apt/sources.list; apt-get update -q 2>&1 | tail -1; for p in ${UB/libasound2t64/libasound2} pulseaudio pulseaudio-utils sox; do apt-get install -yq --allow-downgrades \$p >/dev/null 2>&1 || echo no \$p; done"; }
r user
for V in 1.2.2 nightly; do echo; echo "################ $V on debian:11 $(uname -m)"; r rd /w/pkg/$V.deb
u x :87 -screen 0 1280x800x24 >/dev/null; ux openbox; ux "xterm -geometry 60x10+20+600 -e bash -c 'while :; do date; sleep 0.2; done'"
docker exec -u u -e DISPLAY=:87 box bash -c 'export XDG_RUNTIME_DIR=/run/user/$(id -u); pulseaudio --version; pulseaudio --check || pulseaudio -D --exit-idle-time=-1; sleep 1; pactl load-module module-null-sink sink_name=s1 >/dev/null; pactl set-default-sink s1; pactl info | grep Default'
ux 'export XDG_RUNTIME_DIR=/run/user/$(id -u); sox -q -n -r 48000 -c 2 /tmp/t.wav synth 120 sine 440; paplay /tmp/t.wav'; sleep 2
u server :87 | tail -3; py c5.py $V-debian-11; u logs 6; done
