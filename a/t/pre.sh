. $W/src/lib/lib.sh
pair() { # host and controller containers on Ubuntu 24.04 with the nightly, plus the packages given
  runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb; host_up; host_run
  mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb xterm xinput xdotool x11-utils x11-xkb-utils x11-xserver-utils dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 openbox $* >/tmp/apt.log 2>&1; echo c-apt=\$?; tail -2 /tmp/apt.log"; base ctl :88; }
bin() { [ $1 = nightly ] && echo /usr/bin/rustdesk || cr "find /old/$1 -name rustdesk -type f -perm -u+x"; }
win() { c 'xdotool search --onlyvisible --name "Remote Desktop" | tail -1'; }
