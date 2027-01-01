cd $W; O=$W/out; export O; G=10.77.0.2; export RD_HOST=$G
[ -f pw ] || { umask 077; echo "RDPW=$(openssl rand -hex 8); OSPW=$(openssl rand -hex 4)" > pw; umask 022; }; . ./pw; export RD_PW=$RDPW
SSHO="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=4 -i $W/vmkey"
vm() { ssh $SSHO root@$G "$@" < /dev/null; }
vmsh() { ssh $SSHO root@$G bash -s; }
vmcp() { scp -q $SSHO "$@"; }
mon() { echo "$*" | sudo socat - UNIX-CONNECT:$W/mon.sock >/dev/null; }
wait_ssh() { for _w in $(seq 80); do vm true 2>/dev/null && return 0; sleep 3; done; echo "ssh timeout"; return 1; }
shot() { mon "screendump /tmp/q.ppm"; sleep 1; sudo chmod a+r /tmp/q.ppm; convert /tmp/q.ppm $O/vm-$1.png; echo "guest screen $1: $(identify -format '%wx%h %k colours' $O/vm-$1.png)"; }
ctl() { ( cd $W && PYTHONPATH=$W/py timeout 400 python3 py/ctl.py "$@" ); }
type_() { local t=$1 k; for ((k=0;k<${#t};k++)); do mon "sendkey ${t:$k:1}"; sleep 0.2; done; }
host() { # image url
  sudo chmod 666 /dev/kvm; sudo apt-get update -q >/dev/null
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends qemu-system-x86 qemu-utils cloud-image-utils socat imagemagick ffmpeg python3-protobuf protobuf-compiler tcpdump \
    xvfb openbox xdotool x11-utils tesseract-ocr dbus-x11 libegl1 libgles2 libgl1 libegl-mesa0 libgbm1 libgtk-3-0t64 libxdo3 libva2 libva-drm2 libva-x11-2 libxcb-randr0 libxcb-shape0 libxcb-xfixes0 libxfixes3 libasound2t64 libpulse0 libgstreamer-plugins-base1.0-0 gstreamer1.0-pipewire libayatana-appindicator3-1 > hostapt.log 2>&1; echo "host apt=$?"
  mkdir -p py cl; cp files/rd.py files/ctl.py files/message.proto py/; (cd py; protoc --python_out=. message.proto)
  N=https://github.com/rustdesk/rustdesk/releases/download/nightly
  curl -fsSLo rd.deb $N/rustdesk-1.5.5-x86_64.deb; curl -fsSLo rd.rpm $N/rustdesk-1.5.5-0.x86_64.rpm; sha256sum rd.deb rd.rpm; dpkg-deb -x rd.deb cl
  curl -fsSLo base.img $1; ls -l base.img | awk '{print $5}'; sha256sum base.img
  qemu-img create -q -f qcow2 -F qcow2 -b base.img vm.qcow2 40G; ssh-keygen -q -t ed25519 -N '' -f vmkey
  cat > user-data <<UD
#cloud-config
disable_root: false
ssh_pwauth: false
users:
  - name: alice
    plain_text_passwd: $OSPW
    lock_passwd: false
    shell: /bin/bash
runcmd:
  - mkdir -p /root/.ssh
  - echo "$(cat vmkey.pub)" > /root/.ssh/authorized_keys
UD
  cat > net <<ND
version: 2
ethernets:
  id0:
    match: {macaddress: "52:54:00:12:34:56"}
    addresses: [10.77.0.2/24]
    routes: [{to: 0.0.0.0/0, via: 10.77.0.1}]
    nameservers: {addresses: [8.8.8.8, 1.1.1.1]}
ND
  cloud-localds --network-config=net seed.img user-data
  sudo ip tuntap add tap0 mode tap user $USER; sudo ip addr add 10.77.0.1/24 dev tap0; sudo ip link set tap0 up
  sudo sysctl -qw net.ipv4.ip_forward=1; sudo iptables -t nat -A POSTROUTING -s 10.77.0.0/24 ! -d 10.77.0.0/24 -j MASQUERADE; sudo iptables -I FORWARD -i tap0 -j ACCEPT; sudo iptables -I FORWARD -o tap0 -j ACCEPT
  boot; wait_ssh; vm 'cloud-init status --wait; uname -r; . /etc/os-release; echo $PRETTY_NAME'
}
boot() {
  qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 8192 -device virtio-vga,id=vga0,xres=1280,yres=800 -display none \
    -drive file=vm.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw -device qemu-xhci -device usb-tablet \
    -netdev tap,id=n0,ifname=tap0,script=no,downscript=no -device virtio-net-pci,netdev=n0,mac=52:54:00:12:34:56 \
    -monitor unix:$W/mon.sock,server,nowait -qmp unix:$W/qmp.sock,server,nowait -serial file:$W/serial.log -daemonize
}
pkgs() { vm "export DEBIAN_FRONTEND=noninteractive; apt-get update -q >/dev/null; apt-get install -yq $* > /tmp/apt.log 2>&1; echo apt=\$?; tail -2 /tmp/apt.log"; }
rdopts() { # after the first boot with a display
  vmsh <<X
rustdesk --option custom-rendezvous-server 127.0.0.1; rustdesk --option direct-server Y; rustdesk --option allow-auto-update N; rustdesk --option verification-method use-permanent-password; rustdesk --option allow-drm-capture Y
rustdesk --password $RDPW; sleep 2; systemctl restart rustdesk; sleep 12; grep -E "direct-server|custom-rend|drm" /root/.config/rustdesk/RustDesk2.toml; ss -ltnp | grep 21118 | cut -c1-120
X
}
vmreboot() { vm 'systemctl reboot' || true; sleep 12; wait_ssh; sleep ${1:-25}; }
state() { vmsh <<'X'
for s in $(loginctl list-sessions --no-legend | awk '{print $1}'); do echo "$s $(loginctl show-session $s -p Name -p Type -p Class -p State -p Seat -p Active | tr '\n' ' ')"; done
ps -eo pid,user,lstart,args | grep -E "[r]ustdesk" | cut -c1-210
X
}
# server processes of the guest over time
watcher() { vmcp files/watch.sh root@$G:/root/; vm 'systemctl stop rdwatch 2>/dev/null; rm -f /root/watch.log; systemd-run -q --collect --unit=rdwatch bash /root/watch.sh'; }
xv() { pgrep -x Xvfb >/dev/null || { Xvfb :1 -screen 0 1280x1024x24 >/dev/null 2>&1 & sleep 2; DISPLAY=:1 openbox >/dev/null 2>&1 & sleep 1; }; }
client() { # client [extra args]: a real Flutter client
  xv; rm -rf $W/ch; mkdir -p $W/ch/.config/rustdesk; printf "rendezvous_server = '127.0.0.1:21116'\n[options]\ncustom-rendezvous-server = '127.0.0.1'\nallow-auto-update = 'N'\nenable-check-update = 'N'\n" > $W/ch/.config/rustdesk/RustDesk2.toml
  ( cd $W; exec env -u RD_PW -u GH_TOKEN DISPLAY=:1 HOME=$W/ch XDG_RUNTIME_DIR=$W/ch LIBGL_ALWAYS_SOFTWARE=1 setsid dbus-run-session -- ${CL:-$W/cl}/usr/share/rustdesk/rustdesk --connect $G --password $RDPW "$@" > $W/client.out 2>&1 ) &
}
client_stop() { pkill -f "[u]sr/share/rustdesk/rustdesk" ; sleep 2; pkill -9 -f "[u]sr/share/rustdesk/rustdesk"; sleep 1; }
cshot() { DISPLAY=:1 import -window root $O/c-$1.png; echo "client screen $1: $(tesseract $O/c-$1.png - --psm 11 2>/dev/null | tr '\n' ' ' | tr -s ' ' | cut -c1-300)"; }
clog() { cat $(find $W/ch -name '*.log') 2>/dev/null | grep -aE "onnection closed|eset by|onnected|Retry|reconnect|msgbox|estart|refused|time used|error|ERROR" | grep -vE "HTTP|audit" | tail -${1:-20} | cut -c1-230; }
coredumps() { vm 'coredumpctl list --no-pager 2>/dev/null | tail -12'; }
