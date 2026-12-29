# 10876, controlling side: a PNG in the host's clipboard, what the Linux client offers
. files/lib.sh; get 1.2.6; get nightly; sha256sum files/i.png
for b in host ctl; do start ubuntu:$([ $b = ctl ] && echo 20.04 || echo 24.04); [ $b = host ] && HOST_IP=$IP; docker rename box $b; T=libasound2t64; [ $b = ctl ] && T=libasound2
docker exec -e DEBIAN_FRONTEND=noninteractive $b bash -c "apt-get update -q >/dev/null 2>&1; apt-get install -yq ${UB/libasound2t64/$T} python3-gi gir1.2-gtk-3.0 >/tmp/apt.log 2>&1; echo $b apt=\$?; grep -E '^E' /tmp/apt.log | head -3"; docker exec -e RD_PW $b bash /w/files/box.sh user; done
docker exec ctl bash -c 'dpkg -l | grep -c appindicator'
ds() { docker exec -u u -e DISPLAY=:87 $1 bash -c 'export DBUS_SESSION_BUS_ADDRESS=$(cat /tmp/bus) XDG_RUNTIME_DIR=/run/user/$(id -u) LIBGL_ALWAYS_SOFTWARE=1; '"$2"; }
dd_() { docker exec -d -u u -e DISPLAY=:87 $1 bash -c 'export DBUS_SESSION_BUS_ADDRESS=$(cat /tmp/bus) XDG_RUNTIME_DIR=/run/user/$(id -u) LIBGL_ALWAYS_SOFTWARE=1; '"$2"; }
for HV in 1.2.6 nightly; do for V in 1.2.6 nightly; do echo; echo "################ host $HV, controlling side $V"
docker exec host pkill -x rustdesk; docker exec ctl pkill -x rustdesk; sleep 1; docker exec host bash /w/files/box.sh rd /w/pkg/$HV.deb >/dev/null; docker exec ctl bash /w/files/box.sh rd /w/pkg/$V.deb
for b in host ctl; do docker exec -u u $b bash /w/files/box.sh x :87 -screen 0 1280x900x24 >/dev/null; dd_ $b openbox; done
docker exec -u u host bash /w/files/box.sh server :87 | tail -2; dd_ ctl "rustdesk --connect $HOST_IP --password $RD_PW > /tmp/ui.log 2>&1"; sleep 25
dd_ host 'printf text-b | xclip -selection clipboard'; sleep 4; echo "text: $(ds ctl 'timeout 5 xclip -selection clipboard -o')"
dd_ host 'xclip -selection clipboard -t image/png -i /w/files/i.png'; sleep 6; ds ctl 'echo "targets: $(timeout 8 xclip -selection clipboard -o -t TARGETS | tr "\n" " ")"; timeout 8 xclip -selection clipboard -o -t image/png > /tmp/got.png; ls -l /tmp/got.png | cut -d" " -f5; python3 -c "
import gi; gi.require_version(\"Gtk\", \"3.0\"); from gi.repository import Gtk, Gdk
p = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).wait_for_image(); print(\"GTK paste of an image:\", p and (p.get_width(), p.get_height()))"'
docker cp ctl:/tmp/got.png $O/got-$HV-$V.png >/dev/null; compare -metric AE files/i.png $O/got-$HV-$V.png null: 2>&1 | head -1; echo; docker cp ctl:/fb/Xvfb_screen0 /tmp/s.xwd >/dev/null 2>&1 && convert xwd:/tmp/s.xwd $O/img-$HV-$V.png; done; done
