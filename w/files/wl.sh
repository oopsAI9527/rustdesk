# sourced by every cmd script; the settings below are made once per run
F=$W/src/files; O=$W/out; cd $W
[ -f env ] || { echo "RDPW=$(openssl rand -hex 8); OSPW=$(openssl rand -hex 4)" > env; }; . ./env; export RD_PW=$RDPW
SSHO="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -i $W/vmkey"
vm() { ssh $SSHO -p 2222 root@127.0.0.1 "$@" < /dev/null; }
vmcp() { scp -q $SSHO -P 2222 "$@"; }
mon() { echo "$*" | sudo socat - UNIX-CONNECT:$W/mon.sock > /dev/null; }
wait_ssh() { for i in $(seq 100); do vm true 2>/dev/null && return 0; sleep 3; done; echo "ssh timeout"; return 1; }
# command as alice in her user manager, with the environment the desktop imported
sess() { vm "systemd-run -q -M alice@.host --user --pipe --wait -p StandardInput=null -- bash -c $(printf %q "$1")"; }
sess_bg() { local unit=$1; shift; vm "systemctl -M alice@.host --user reset-failed $unit 2>/dev/null; systemctl -M alice@.host --user stop $unit 2>/dev/null; rm -f /tmp/$unit.log; systemd-run -q -M alice@.host --user --unit=$unit -p StandardOutput=append:/tmp/$unit.log -p StandardError=append:/tmp/$unit.log -- bash -c $(printf %q "$*")"; }
screen() { mon "screendump /tmp/q.ppm"; sleep 1; sudo chmod a+r /tmp/q.ppm; convert /tmp/q.ppm $O/screen-$1.png; echo "screen $1: $(identify -format '%wx%h %k colours' $O/screen-$1.png)"; }
ctl() { PYTHONPATH=$W/pb timeout 400 python3 $F/wlctl.py "$@"; }
host() {
  sudo chmod 666 /dev/kvm; sudo apt-get update -q > /dev/null
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends qemu-system-x86 qemu-utils cloud-image-utils socat imagemagick python3-protobuf protobuf-compiler python3-av python3-pil python3-numpy > /tmp/apt.log 2>&1; echo host apt=$?
  mkdir -p pb; protoc --python_out=pb -I $F $F/message.proto
  ssh-keygen -q -t ed25519 -N '' -f vmkey
  cat > user-data <<UD
#cloud-config
disable_root: false
ssh_pwauth: false
growpart: {mode: auto, devices: ['/']}
users:
  - name: alice
    plain_text_passwd: $OSPW
    lock_passwd: false
    shell: /bin/bash
runcmd:
  - mkdir -p /root/.ssh
  - echo "$(cat vmkey.pub)" > /root/.ssh/authorized_keys
  - chmod 600 /root/.ssh/authorized_keys
UD
  cloud-localds seed.img user-data
}
boot_vm() { # display device
  sudo rm -f $W/mon.sock
  sudo qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m ${MEM:-11000} $1 -display none -drive file=vm.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22,hostfwd=tcp:127.0.0.1:21118-:21118 -device virtio-net-pci,netdev=n0 \
    -device qemu-xhci -device usb-tablet -monitor unix:$W/mon.sock,server,nowait -serial file:$O/serial.log -daemonize
  wait_ssh; vm 'cloud-init status --wait; uname -r'
}
arch_vm() { # packages
  curl -sfLo base.img https://geo.mirror.pkgbuild.com/images/latest/Arch-Linux-x86_64-cloudimg.qcow2
  echo "3de1de012f79d1a1f7b06be245563f37074f02502361016419e3dcb35e64cb29  base.img" | sha256sum -c || return 1
  qemu-img create -q -f qcow2 -F qcow2 -b base.img vm.qcow2 40G
  boot_vm "${DISPDEV:--device virtio-vga,max_outputs=2,xres=1920,yres=1080}"
  vm "pacman -Syu --noconfirm --needed $1 sddm gtk3 python-gobject python-cairo python-dbus at-spi2-core pipewire wireplumber gst-plugin-pipewire gst-plugins-base gst-plugins-good xdotool libappindicator-gtk3 libpulse libva alsa-lib libxcb libxfixes wl-clipboard ttf-dejavu sudo > /tmp/pacman.log 2>&1; echo pacman=\$?; tail -2 /tmp/pacman.log; ln -sf libxdo.so.4 /usr/lib/libxdo.so.3"
  vmcp $F/pat.py $F/share.py root@127.0.0.1:/usr/local/bin/; vm 'chmod 755 /usr/local/bin/*.py; echo "* hard core unlimited" > /dev/null'
}
autologin() { vm "mkdir -p /etc/sddm.conf.d; printf '[Autologin]\nUser=alice\nSession=$1\n' > /etc/sddm.conf.d/a.conf; systemctl enable sddm; systemctl set-default graphical.target"; }
reboot() { vm 'systemctl reboot' || true; sleep 15; wait_ssh; sleep ${1:-30}; }
where() { vm 'loginctl list-sessions --no-legend | grep seat0; ps -eo pid,user,args | grep -E "[r]ustdesk --" | cut -c1-150; p=$(pgrep -f "^/usr/(share|lib)/rustdesk/rustdesk --server" | tail -1); [ -n "$p" ] && tr "\0" "\n" < /proc/$p/environ | grep -E "^(DISPLAY|XAUTHORITY|WAYLAND_DISPLAY|DBUS_SESSION)" | tr "\n" " "; echo; ss -ltnp | grep -c 21118'; }
# rd <version|nightly>: replaces the installed RustDesk and its settings by that release's deb
rd() {
  local v=$1 f=rustdesk-$1-x86_64.deb t=$1; [ $v = nightly ] && f=rustdesk-1.5.5-x86_64.deb
  [ -f deb-$v ] || curl -sfLo deb-$v https://github.com/rustdesk/rustdesk/releases/download/$t/$f || { echo "no $v"; return 1; }
  echo "### RustDesk $v $(sha256sum deb-$v | cut -c1-16)"; vmcp deb-$v root@127.0.0.1:/root/rd.deb
  ssh $SSHO -p 2222 root@127.0.0.1 bash -s <<X
systemctl stop rustdesk 2>/dev/null; pkill -9 -x rustdesk; sleep 1; rm -rf /usr/share/rustdesk /usr/lib/rustdesk /root/.config/rustdesk /home/alice/.config/rustdesk /root/.local/share/logs/RustDesk /home/alice/.local/share/logs/RustDesk /tmp/RustDesk*
mkdir -p /tmp/x; rm -rf /tmp/x/*; cd /tmp/x; if command -v dpkg-deb >/dev/null; then dpkg-deb -x /root/rd.deb .; else bsdtar -xf /root/rd.deb; bsdtar -xf data.tar.*; rm -f data.tar.* control.tar.* debian-binary; fi; cp -a usr/. /usr/; R=\$(ls -d /usr/share/rustdesk/rustdesk /usr/lib/rustdesk/rustdesk 2>/dev/null | head -1); ln -sf \$R /usr/bin/rustdesk
s=\$(find /usr/share/rustdesk /usr/lib/rustdesk usr -name rustdesk.service 2>/dev/null | head -1); sed "s#pkill#/usr/bin/pkill#" \$s > /etc/systemd/system/rustdesk.service
ldd \$(dirname \$R)/lib/librustdesk.so | grep "not found"
for h in /root /home/alice; do mkdir -p \$h/.config/rustdesk; printf "password = '$RDPW'\nsalt = 'abcdef'\n" > \$h/.config/rustdesk/RustDesk.toml
printf "[options]\ndirect-server = 'Y'\ncustom-rendezvous-server = '127.0.0.1'\nallow-auto-update = 'N'\nverification-method = 'use-permanent-password'\nenable-check-update = 'N'\n" > \$h/.config/rustdesk/RustDesk2.toml; done; chown -R alice: /home/alice/.config
systemctl daemon-reload; systemctl enable rustdesk 2>/dev/null; systemctl start rustdesk; sleep 8
for kv in "custom-rendezvous-server 127.0.0.1" "direct-server Y" "allow-auto-update N" "verification-method use-permanent-password" "approve-mode password" "allow-hide-cm Y"; do timeout 10 rustdesk --option \$kv >/dev/null 2>&1; done
timeout 10 rustdesk --password $RDPW 2>&1 | tail -1; sleep 1; systemctl restart rustdesk; sleep 12; grep -c direct-server /root/.config/rustdesk/RustDesk2.toml /home/alice/.config/rustdesk/RustDesk2.toml
X
  where
}
pat() { sess_bg pat "python3 /usr/local/bin/pat.py ${1:-0} ${2:-10}"; sleep 3; vm 'head -4 /tmp/pat.log'; }
patlog() { vm "grep -E '${1:-BTN|KEY}' /tmp/pat.log | tail -${2:-20}"; }
# answers the portal's picker while a login waits: share_bg <screen>; share_log
share_bg() { rm -f /tmp/share.txt; ( for i in $(seq ${2:-14}); do sleep 1; sess "python3 /usr/local/bin/share.py ${1:-Virtual-1}" > /tmp/s1.txt 2>&1; grep -qv "no picker" /tmp/s1.txt && { echo "t+$i"; cat /tmp/s1.txt; } >> /tmp/share.txt; grep -q "^press" /tmp/s1.txt && [ -z "$KEEP" ] && break; done ) & }
share_log() { wait; echo "-- picker:"; cat /tmp/share.txt 2>/dev/null || echo "none appeared"; }
rlogs() { vm "for f in \$(ls -t /home/alice/.local/share/logs/RustDesk/server/*.log /root/.local/share/logs/RustDesk/service/*.log 2>/dev/null | head -${2:-2}); do echo \"== \$f\"; grep -aE '${1:-ERROR|WARN|panic|ortal|ipewire|DISPLAY|ompositor}' \$f | grep -avE 'heartbeat|STUN|nat:|HTTP|TCP proxy|hwcodec|Audit' | tail -14 | cut -c1-230; done"; }

# cpu <seconds>: CPU share of the --server process and of the whole machine
cpu() { vm "p=\$(pgrep -f '^/usr/(share|lib)/rustdesk/rustdesk --server' | tail -1); a=\$(awk '{print \$14+\$15}' /proc/\$p/stat); sleep $1; b=\$(awk '{print \$14+\$15}' /proc/\$p/stat); echo \"server cpu \$(( (b-a)*100/($1*100) ))% of one core over $1 s\""; }
CHARS='abcXYZ0189.,;:!?@#$%&*()-_=+[]{}<>/'
keys_seen() { vm "grep KEY /tmp/pat.log | awk '{print \$3}' | grep -vE '^(Shift|Control|Alt|ISO)' | tr '\n' ' '"; echo; }
# heads <WxH> ... : restarts the guest with one more output per argument
heads() {
  vm 'systemctl poweroff' || true; for i in $(seq 40); do pgrep -x qemu-system-x86 >/dev/null || pgrep -f 'qemu-system-x86_64 -enable' >/dev/null || break; sleep 1; done; sleep 2; sudo pkill -9 -f 'qemu-system-x86_64 -enable'; sleep 1; pkill -f vnchead.py
  local v= n=0 a; for a in "$@"; do n=$((n+1)); v="$v -vnc 127.0.0.1:$n,display=vga0,head=$n"; done
  boot_vm "-device virtio-vga,id=vga0,max_outputs=$((n+1)),xres=${XR:-1920},yres=${YR:-1080} $v"; n=0
  for a in "$@"; do n=$((n+1)); (setsid nohup python3 $F/vnchead.py $((5900+n)) ${a%x*} ${a#*x} > vnc$n.log 2>&1 &); done; sleep 25; cat vnc*.log; vm 'grep -H . /sys/class/drm/card*-*/status'
}
screenh() { mon "screendump /tmp/q$2.png -f png vga0 $2"; sleep 1; sudo cp /tmp/q$2.png $O/screen-$1-head$2.png; sudo chmod a+r $O/screen-$1-head$2.png; echo "screen $1 head $2: $(identify -format '%wx%h %k colours' $O/screen-$1-head$2.png)"; }
# rdpkg <version|nightly> <rpm|deb>: installs that release's own package with the distribution's package manager
rdpkg() {
  local v=$1 k=$2 t=$1 n=$1; [ $v = nightly ] && n=1.5.5; local f=rustdesk-$n-x86_64.deb; [ $k = rpm ] && f=rustdesk-$n-0.x86_64.rpm
  [ -f pkg-$v.$k ] || curl -sfLo pkg-$v.$k https://github.com/rustdesk/rustdesk/releases/download/$t/$f || { echo "no $v"; return 1; }
  echo "### RustDesk $v $f $(sha256sum pkg-$v.$k | cut -c1-16)"; vmcp pkg-$v.$k root@127.0.0.1:/root/rd.$k
  ssh $SSHO -p 2222 root@127.0.0.1 bash -s <<X
if [ $k = rpm ]; then dnf -y remove rustdesk >/dev/null 2>&1; else DEBIAN_FRONTEND=noninteractive apt-get purge -yq rustdesk >/dev/null 2>&1; fi
pkill -9 -x rustdesk; sleep 1; rm -rf /root/.config/rustdesk /home/alice/.config/rustdesk /root/.local/share/logs/RustDesk /home/alice/.local/share/logs/RustDesk /tmp/RustDesk*
if [ $k = rpm ]; then dnf -y install /root/rd.rpm > /tmp/rdinst.log 2>&1; else DEBIAN_FRONTEND=noninteractive apt-get install -yq /root/rd.deb > /tmp/rdinst.log 2>&1; fi; echo "install=\$?"; tail -2 /tmp/rdinst.log
sleep 6; for h in /root /home/alice; do mkdir -p \$h/.config/rustdesk; printf "password = '$RDPW'\nsalt = 'abcdef'\n" > \$h/.config/rustdesk/RustDesk.toml
printf "[options]\ndirect-server = 'Y'\ncustom-rendezvous-server = '127.0.0.1'\nallow-auto-update = 'N'\nverification-method = 'use-permanent-password'\nenable-check-update = 'N'\n" > \$h/.config/rustdesk/RustDesk2.toml; done; chown -R alice: /home/alice/.config
svc() { if command -v systemctl >/dev/null; then systemctl \$1 rustdesk; else pkill -9 -x rustdesk; sleep 1; [ \$1 = stop ] || (setsid nohup /usr/bin/rustdesk --service >/var/log/rustdesk-service.log 2>&1 &); fi; }
svc restart; sleep 8
for kv in "custom-rendezvous-server 127.0.0.1" "direct-server Y" "allow-auto-update N" "verification-method use-permanent-password"; do timeout 10 rustdesk --option \$kv >/dev/null 2>&1; done
timeout 10 rustdesk --password $RDPW 2>&1 | tail -1; sleep 1; svc restart; sleep 12
X
  where
}
