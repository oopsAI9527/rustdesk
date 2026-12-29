. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb xfwm4 xfce4-settings xfconf xterm xdotool dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core gnome-themes-extra xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas libglib2.0-bin >/tmp/apt.log 2>&1; echo apt=\$?; mkdir -p /usr/share/xdg-desktop-portal; printf '[preferred]\ndefault=gtk\n' > /usr/share/xdg-desktop-portal/xfce-portals.conf; ls /usr/share/xdg-desktop-portal /usr/share/xdg-desktop-portal/portals"; base ctl :88; old 1.2.0 rustdesk-1.2.0-$ARCH.deb
ENVS="-e XDG_CURRENT_DESKTOP=XFCE"; RD='gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read'
col() { convert $O/$1.png -format "  %[fx:mean<0.35?\"DARK\":\"light\"] (mean brightness of the window %[fx:mean])\n" -gravity center -crop 700x500+0+0 +repage info:; }
gs() { c "gsettings set org.gnome.desktop.interface color-scheme $1; gsettings set org.gnome.desktop.interface gtk-theme $2; sleep 1; echo \"gsettings: \$(gsettings get org.gnome.desktop.interface color-scheme) \$(gsettings get org.gnome.desktop.interface gtk-theme); portal: \$($RD org.freedesktop.appearance color-scheme 2>&1 | cut -c1-60) \$($RD org.gnome.desktop.interface gtk-theme 2>&1 | cut -c1-60)\""; }
run() { conf ctl; [ -n "$3" ] && c "echo 'theme = \"$3\"' >> ~/.config/rustdesk/RustDesk_local.toml"; bg "exec $2 > /tmp/ui.log 2>&1"; sleep 20; shot $1; col $1; }
stop() { cr 'pkill -x rustdesk; sleep 1; pkill -9 -x rustdesk; true'; }
for p in portal noportal; do for v in 1.2.0 nightly; do B=$(bin $v); echo "##### $v, $p"; cr 'pkill xdg-desktop; pkill dconf; true'; [ $p = noportal ] && cr 'mkdir -p /off; mv /usr/share/dbus-1/services/org.freedesktop.portal.Desktop.service /off/ 2>/dev/null; true'
ctl_x 1280x800; bg xfsettingsd; bg xfwm4; sleep 2; [ $p = portal ] && { bg /usr/libexec/xdg-desktop-portal-gtk; sleep 1; bg /usr/libexec/xdg-desktop-portal; sleep 3; }
echo "-- desktop light"; gs default Adwaita; run t2-$p-$v-light $B
echo "-- changed to color-scheme prefer-dark while it runs"; gs prefer-dark Adwaita; sleep 3; shot t2-$p-$v-live; col t2-$p-$v-live; stop
echo "-- started with color-scheme prefer-dark"; run t2-$p-$v-pdark $B; stop
echo "-- started with only the GTK theme name Adwaita-dark in gsettings"; gs default Adwaita-dark; run t2-$p-$v-gtkname $B; stop
echo "-- light desktop, Dark chosen in RustDesk"; gs default Adwaita; run t2-$p-$v-explicit $B dark; stop; done; done
