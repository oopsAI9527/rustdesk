. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb; get 1.2.1 rustdesk-1.2.1-$ARCH.deb 1.2.1.deb
main() { conf $C; ctl_x 1000x700; bg openbox; sleep 1; bg "env $3 $2 > /tmp/ui.log 2>&1; echo \"exit=\$?\" >> /tmp/ui.log"; sleep 18; echo "processes: $(c 'pgrep -xc rustdesk')"; shot $1; c "grep -avE '^flutter: |^$' /tmp/ui.log | sort | uniq -c | head -12 | cut -c1-230"; cr 'pkill -x rustdesk; sleep 1; pkill -9 -x rustdesk; true'; }
img=ubuntu:20.04; mk ub20 $img; C=ub20
cr "$APT /pkg/nightly.deb xvfb openbox xterm xdotool dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core mesa-utils >/tmp/apt.log 2>&1; echo apt=\$?; mkdir -p /old/1.2.1; dpkg-deb -x /pkg/1.2.1.deb /old/1.2.1; ls /usr/lib/aarch64-linux-gnu/dri | tr '\n' ' '"; base ub20 :88
# the board's driver name with no usable driver behind it, the software driver installed
RK="-u LIBGL_ALWAYS_SOFTWARE MESA_LOADER_DRIVER_OVERRIDE=rockchip"
# GLES present but every GL call goes to an EGL without a working context: libGLESv2 of the vendor missing
cr 'mkdir -p /nogles; printf "int x;" > /tmp/x.c; true'
for v in 1.2.1 nightly; do B=$(bin $v); echo "#### $v, driver name rockchip"; main gl2-$v-rk $B "$RK"; echo "#### $v, driver name rockchip, LIBGL_ALWAYS_SOFTWARE=1"; main gl2-$v-rksw $B "MESA_LOADER_DRIVER_OVERRIDE=rockchip"; echo "#### $v, GLX only, EGL cannot be set up"; main gl2-$v-noegl $B "-u LIBGL_ALWAYS_SOFTWARE __EGL_VENDOR_LIBRARY_DIRS=/nowhere __EGL_VENDOR_LIBRARY_FILENAMES="; done
