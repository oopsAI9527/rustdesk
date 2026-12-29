. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb; get nightly rustdesk-1.5.5-$ARCH.AppImage nightly.AppImage; chmod +x $W/pkg/*.AppImage
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb openbox xterm xdotool dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core fonts-noto-cjk fontconfig >/tmp/apt.log 2>&1; echo c-apt=\$?; uname -m; fc-match sans:lang=zh-cn"; base ctl :88; old 1.2.3 rustdesk-1.2.3-$ARCH.deb
export LANGID=zh-cn
for v in 1.2.3 nightly; do for l in zh-cn en; do export LANGID=$l; conf ctl; c 'mkdir -p ~/.config/rustdesk/peers; printf "[options]\nalias = \"中文电脑\"\n[info]\nusername = \"用户\"\nhostname = \"主机\"\nplatform = \"Linux\"\n" > ~/.config/rustdesk/peers/123456789.toml'
ctl_x 1000x700; bg openbox; sleep 1; bg "exec $(bin $v) > /tmp/ui.log 2>&1"; sleep 22; shot cjk-$ARCH-$v-$l; cr 'pkill -x rustdesk; sleep 1; pkill -9 -x rustdesk; true'; done; done
