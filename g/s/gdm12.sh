export IMG=https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2; . files/lib.sh; host
pkgs gnome-core gdm3 xserver-xorg systemd-coredump; rustdesk; reboot 40; options
vm 'rustdesk --option allow-drm-capture Y; sleep 2; dpkg -l libegl-mesa0 libgl1-mesa-dri libgbm1 gdm3 | awk "/^ii/{print \$2,\$3}"; find / -xdev -name "libdrmtap.so*" -ls 2>/dev/null'; reboot 45
look() { vm 'coredumpctl list --no-pager 2>&1 | tail -6; for f in $(find /var/lib/gdm3 /home/alice /root -path "*logs/RustDesk*" -name "*.log" -newer /tmp/mark); do echo "== $f"; grep -aE "drm|DRM|signal|panic|ERROR" $f | grep -vE "HTTP|heartbeat|STUN" | tail -12 | cut -c1-260; done'; }
type_() { local t=$1 k; for ((k=0;k<${#t};k++)); do mon "sendkey ${t:$k:1}"; sleep 0.2; done; }
swap() { vmcp ../libs/libdrmtap.so root@127.0.0.1:/root/libdrmtap.so; vm 'L=$(readlink -f $(find /usr/lib/rustdesk /usr/share/rustdesk -name "libdrmtap.so*" | head -1)); [ -f /root/orig.so ] || cp $L /root/orig.so; systemctl stop rustdesk; pkill -9 -x rustdesk; sleep 1; cat /root/libdrmtap.so > $L; ls -l $L; sha256sum $L /root/orig.so | cut -c1-90; systemctl start rustdesk; sleep 10'; }
for V in pinned fixed; do echo "################ libdrmtap: $V"; [ $V = fixed ] && { swap; }; vm 'touch /tmp/mark'; reboot 45; vm 'touch /tmp/mark'
echo "#### $V greeter"; ctl $V-greeter 15; shot $V-greeter; look
echo "#### $V session"; mon "sendkey ret"; sleep 3; type_ $OSPW; mon "sendkey ret"; sleep 30; vm 'touch /tmp/mark'; state | head -8; ctl $V-session 20 "abc"; shot $V-session; look; done
