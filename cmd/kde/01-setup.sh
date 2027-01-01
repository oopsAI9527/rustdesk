vmsh <<'X'
grep -iE "no match|problem|error|fail" /tmp/dnf.log | head; 
dnf -y install --skip-unavailable --setopt=install_weak_deps=False sddm sddm-wayland-plasma plasma-workspace plasma-desktop plasma-workspace-wayland kwin konsole xdg-desktop-portal-kde pipewire pipewire-pulseaudio wireplumber mesa-dri-drivers mesa-libEGL mesa-libGLES gdb systemd-coredump procps-ng iproute xorg-x11-server-Xwayland google-noto-sans-fonts dejavu-sans-fonts > /tmp/dnf.log 2>&1; echo dnf=$?; tail -3 /tmp/dnf.log
rpm -q sddm plasma-workspace kwin mesa-dri-drivers pipewire; ls /usr/share/wayland-sessions; cat /usr/lib/sddm/sddm.conf.d/*.conf | head -30; systemctl enable sddm || systemctl enable plasmalogin; systemctl set-default graphical.target
dnf -y install /root/rd.rpm > /tmp/rd.log 2>&1; echo rustdesk=$?; tail -4 /tmp/rd.log; systemctl enable --now rustdesk; systemctl is-active rustdesk
X
vmreboot 45; state; shot greeter0
rdopts; vmreboot 45; state; shot greeter1
vm 'journalctl -b --no-pager | grep -iE "sddm|kwin" | tail -12 | cut -c1-220'
