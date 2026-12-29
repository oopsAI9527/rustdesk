. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb; get nightly rustdesk-1.5.5-$ARCH.AppImage nightly.AppImage; get 1.2.1 rustdesk-1.2.1-$ARCH.AppImage 1.2.1.AppImage; chmod +x $W/pkg/*.AppImage
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb openbox xterm xdotool dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core fontconfig >/tmp/apt.log 2>&1; echo c-apt=\$?; dpkg -l rustdesk | tail -1 | cut -c1-90; uname -m"; base ctl :88
for v in 1.2.1 1.2.3 1.3.0; do old $v rustdesk-$v-$ARCH.deb; done
main() { conf ctl; ctl_x 1000x700; bg openbox; sleep 1; bg "exec $2 > /tmp/ui.log 2>&1"; sleep 22; shot $ARCH-$1; cr 'pkill -x rustdesk; pkill -f AppRun; sleep 1; pkill -9 -x rustdesk; true'; }
all() { for v in 1.2.1 1.2.3 1.3.0 nightly; do echo "#### $1 $v"; main $1-$v $(bin $v); done; for v in 1.2.1 nightly; do echo "#### $1 $v AppImage"; main $1-$v-appimage "env APPIMAGE_EXTRACT_AND_RUN=1 /pkg/$v.AppImage"; done; }
export LANGID=zh-cn
echo "#### no Chinese font"; main nofont-nightly /usr/bin/rustdesk
cr "$APT fonts-wqy-microhei >/dev/null 2>&1; fc-match sans:lang=zh-cn"; all wqy
cr "$APT fonts-noto-cjk >/dev/null 2>&1; apt-get purge -yq fonts-wqy-microhei >/dev/null 2>&1; fc-cache -f; fc-match sans:lang=zh-cn"; all noto
