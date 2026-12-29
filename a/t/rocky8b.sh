. $W/src/t/pre.sh; sudo chmod 666 /dev/kvm; runner_tools qemu-system-x86 qemu-utils cloud-image-utils socat; cd $W
get nightly rustdesk-1.5.5-0.x86_64.rpm nightly.rpm; get 1.1.9 rustdesk-1.1.9-fedora28-centos8.rpm 1.1.9.rpm
curl -fsSLo base.img https://dl.rockylinux.org/pub/rocky/8/images/x86_64/Rocky-8-GenericCloud-Base.latest.x86_64.qcow2; qemu-img create -q -f qcow2 -F qcow2 -b base.img vm.qcow2 40G; ssh-keygen -q -t ed25519 -N '' -f vmkey; OSPW=$(openssl rand -hex 4)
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
cloud-localds seed.img user-data
qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 8192 -device virtio-vga,xres=1280,yres=800 -display none -drive file=vm.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22,hostfwd=tcp:127.0.0.1:21118-:21118 -device virtio-net-pci,netdev=n0 -device usb-ehci -device usb-tablet -monitor unix:$W/mon.sock,server,nowait -serial file:$O/serial.log -daemonize
SO="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -i $W/vmkey"; vm() { ssh $SO -p 2222 root@127.0.0.1 "$@" </dev/null; }; mon() { echo "$*" | sudo socat - UNIX-CONNECT:$W/mon.sock >/dev/null; sleep 0.15; }
wssh() { for i in $(seq 80); do vm true 2>/dev/null && return; sleep 3; done; echo ssh-timeout; }; vshot() { mon "screendump /tmp/q.ppm"; sleep 1; sudo chmod a+r /tmp/q.ppm; convert /tmp/q.ppm $O/rocky-$1.png; echo "screen $1 $(identify -format '%wx%h %k colours' $O/rocky-$1.png)"; }
typ() { for k in $(echo "$1" | grep -o .); do mon "sendkey $k"; done; }
launch() { mon "sendkey meta_l"; sleep 4; typ rustdesk; sleep 4; vshot $1-search; mon "sendkey ret"; sleep 20; vshot $1-started; vm 'ps -eo user,args | grep [r]ustdesk | cut -c1-90'; }
wssh; vm 'cloud-init status --wait; . /etc/os-release; echo $PRETTY_NAME; ldd --version | head -1; setenforce 0; dnf -y -q install epel-release >/dev/null 2>&1; dnf -y -q groupinstall "Server with GUI" > /tmp/g.log 2>&1; echo gui=$?; systemctl set-default graphical.target; mkdir -p /etc/gdm; printf "[daemon]\nAutomaticLoginEnable=True\nAutomaticLogin=alice\nWaylandEnable=false\n" > /etc/gdm/custom.conf; mkdir -p /home/alice/.config; echo yes > /home/alice/.config/gnome-initial-setup-done; chown -R alice: /home/alice/.config'
scp -q $SO -P 2222 pkg/*.rpm root@127.0.0.1:/root/
for v in 1.1.9 nightly; do echo "############ $v"; vm "dnf -y -q remove rustdesk >/dev/null 2>&1; dnf -y install /root/$v.rpm > /tmp/i.log 2>&1 || { dnf -y -q install libXdamage libXtst pulseaudio-libs python3-pip curl gtk3 alsa-lib libXrandr >/dev/null 2>&1; rpm -i --nodeps /root/$v.rpm; echo forced past the missing font package; }; echo install=\$?; tail -4 /tmp/i.log; rpm -q rustdesk; systemctl is-enabled rustdesk; systemctl reboot"; sleep 25; wssh; sleep 45; vshot $v-boot
vm 'systemctl is-active rustdesk; systemctl is-enabled rustdesk; loginctl list-sessions --no-legend; ps -eo user,args | grep [r]ustdesk | cut -c1-90; journalctl -b -u rustdesk --no-pager | tail -5 | cut -c1-200; for f in $(find /usr -name "librustdesk.so" -o -name rustdesk -type f -perm -u+x | grep -v doc); do echo "$f: $(ldd $f 2>&1 | grep -E "not found" | sort -u | tr "\n" " ")"; done'
mon "sendkey esc"; launch $v; vm 'journalctl -b --no-pager _UID=1000 | grep -i rustdesk | tail -8 | cut -c1-220; for p in $(coredumpctl list --no-legend --no-pager 2>/dev/null | awk "{print \$5}" | tail -3); do coredumpctl info --no-pager $p | grep -E "Command Line|Signal|Timestamp|Message|#[0-9] " | head -16 | cut -c1-150; done; journalctl -b --no-pager | grep -iE "rustdesk.*(panic|appindicator|abort|tray)" | tail -8 | cut -c1-260; P=$(pgrep -u alice -x gnome-shell | head -1); export $(tr "\0" "\n" < /proc/$P/environ | grep -E "^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|HOME|USER)="); echo "-- tray by hand"; setpriv --reuid=alice --regid=alice --init-groups timeout 8 rustdesk --tray 2>&1 | grep -v "^flutter" | tail -8 | cut -c1-260; echo "exit=${PIPESTATUS[0]}"'; done
