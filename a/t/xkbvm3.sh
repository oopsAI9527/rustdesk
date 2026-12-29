cd $W/src/vm; . files/lib.sh; O2=$O; host
pkgs xserver-xorg lightdm i3 xfce4 gnome-shell gnome-session gnome-settings-daemon gnome-session-xsession wmctrl xterm xinput xdotool x11-xkb-utils x11-xserver-utils dbus-x11 procps
rustdesk
vmsh <<'X'
printf 'XKBMODEL="pc105"\nXKBLAYOUT="de"\nXKBVARIANT=""\nXKBOPTIONS=""\nBACKSPACE="guess"\n' > /etc/default/keyboard; udevadm trigger --subsystem-match=input --action=change
mkdir -p /etc/lightdm/lightdm.conf.d; printf '[Seat:*]\nautologin-user=alice\nautologin-session=i3\n' > /etc/lightdm/lightdm.conf.d/50.conf; systemctl set-default graphical.target >/dev/null 2>&1; echo /usr/sbin/lightdm > /etc/X11/default-display-manager; systemctl disable gdm3 gdm 2>/dev/null; systemctl enable --force lightdm 2>/dev/null; readlink /etc/systemd/system/display-manager.service; sudo -u alice mkdir -p /home/alice/.config/i3; printf 'font pango:mono 8\n' > /home/alice/.config/i3/config; chown -R alice: /home/alice/.config
X
cat > $W/keys.py <<'P'
import os, sys, time
sys.path.insert(0, 'py'); import rd, message_pb2 as pb
c = rd.Conn(); c.log_in()
c.hold(9)
for k in (47, 48, 52, 29, 20, 36):
    for down in (True, False):
        m = pb.Message(); m.key_event.mode = pb.KeyboardMode.Map; m.key_event.chr = k; m.key_event.down = down; c.send(m); time.sleep(0.05)
    time.sleep(0.15)
c.hold(2); c.close()
P
Q='XT=$(xinput list | grep "XTEST keyboard" | grep -oE "id=[0-9]+" | cut -d= -f2); echo "  setxkbmap -query: $(setxkbmap -query | tr -s " \n" " ")"; echo "  key 47 on the XTEST keyboard: $(xkbcomp -i $XT $DISPLAY - 2>/dev/null | grep -A3 "key <AC10>" | grep -oE "\[[^]]*\]" | head -1)"; xinput list --name-only | tr "\n" ";"'
phys() { for k in semicolon apostrophe z y minus ret; do mon "sendkey $k"; sleep 0.3; done; sleep 1; vm 'tail -1 /tmp/typed'; }
first=1; for s in i3 xfce gnome-xorg; do echo "############ session $s, layout de from the X server configuration"; vm "sed -i 's/^autologin-session=.*/autologin-session=$s/' /etc/lightdm/lightdm.conf.d/50.conf; ls /usr/share/xsessions | tr '\n' ' '"; reboot 35; [ $first = 1 ] && { options >/dev/null; first=0; }; sleep 5
case $s in i3) P=i3;; xfce) P=xfce4-session;; *) P=gnome-shell;; esac; vm "loginctl show-session \$(loginctl list-sessions --no-legend | awk '\$3==\"alice\"{print \$1; exit}') -p Type -p Desktop | tr '\n' ' '; pgrep -u alice -x $P >/dev/null && echo $P runs"
xs $P "$Q"; xs $P 'rm -f /tmp/typed; setsid xterm -T TYPED -e "cat > /tmp/typed" >/dev/null 2>&1 </dev/null & sleep 3'
foc() { xs $P 'W=$(xdotool search --onlyvisible --name TYPED | tail -1); xdotool windowactivate $W 2>/dev/null; xdotool windowfocus $W; sleep 0.5'; }
rdk() { ( sleep 6; foc ) >/dev/null 2>&1 & RD_HOST=127.0.0.1 python3 $W/keys.py 2>&1 | tail -1; wait; vm 'tail -1 /tmp/typed'; }
foc; [ $s = gnome-xorg ] && { mon "sendkey esc"; sleep 2; foc; }
echo "physical keyboard (QEMU):      $(phys)"; echo "RustDesk session, Map mode:    $(rdk)"; foc; echo "xdotool in the session:        $(xs $P 'for k in 47 48 52 29 20 36; do xdotool key $k; sleep 0.2; done; sleep 0.5'; vm 'tail -1 /tmp/typed')"; shot xkb3-$s
xs $P 'setxkbmap de'; echo "after 'setxkbmap de', RustDesk: $(rdk)"; vm 'echo "all lines: $(tr "\n" "|" < /tmp/typed)"'; shot xkb3-$s-end; done
mkdir -p ../../out; cp out/* ../../out/
