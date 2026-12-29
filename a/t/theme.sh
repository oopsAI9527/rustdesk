. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-$ARCH.deb nightly.deb
mk ctl ubuntu:24.04; cr "$APT /pkg/nightly.deb xvfb xfwm4 xfce4-settings xfconf xterm xdotool dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 libvdpau1 libpulse0 fonts-dejavu-core gnome-themes-extra xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas libglib2.0-bin >/tmp/apt.log 2>&1; echo apt=\$?"; base ctl :88; old 1.2.0 rustdesk-1.2.0-$ARCH.deb
avg() { convert $O/$1.png -crop 60x60+${2:-640}+${3:-560} -resize 1x1 -format '%[pixel:p{0,0}]' info:; echo " = colour of the page in $1"; }
main() { conf ctl; bg "exec env $3 $2 > /tmp/ui.log 2>&1"; sleep 20; shot $1; avg $1; }
stop() { cr 'pkill -x rustdesk; sleep 1; pkill -9 -x rustdesk; true'; }
for v in 1.2.0 nightly; do B=$(bin $v); echo "##### $v"
ctl_x 1280x800; bg xfsettingsd; bg xfwm4; sleep 2; c 'xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita; gsettings reset org.gnome.desktop.interface color-scheme'
echo "-- light desktop"; main theme-$v-light $B; stop
echo "-- GTK theme Adwaita-dark chosen in Xfce"; c 'xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita-dark; sleep 1; xfconf-query -c xsettings -p /Net/ThemeName'; bg 'exec zenity --info 2>/dev/null'; main theme-$v-gtkdark $B
echo "-- switched back while it runs"; c 'xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita; sleep 3'; shot theme-$v-gtkback; avg theme-$v-gtkback; stop
echo "-- color-scheme prefer-dark through the portal, light GTK theme"; c 'gsettings set org.gnome.desktop.interface color-scheme prefer-dark; pgrep -a xdg-desktop-por | cut -c1-80'; bg /usr/libexec/xdg-desktop-portal-gtk; bg /usr/libexec/xdg-desktop-portal; sleep 3; c 'gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read org.freedesktop.appearance color-scheme'; main theme-$v-portal $B; stop; done
