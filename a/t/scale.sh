. $W/src/t/pre.sh; pair xfwm4 xfce4-settings kwin-x11 fonts-dejavu-core zenity xsettingsd; for v in 1.2.3; do old $v rustdesk-$v-$ARCH.deb; done
geo() { c 'for w in $(xdotool search --onlyvisible --class rustdesk); do echo "$(xdotool getwindowname $w) $(xdotool getwindowgeometry $w | tail -2 | tr -s " \n" " ")"; done'; }
stop() { cr 'pkill -x rustdesk; pkill zenity; pkill xsettingsd; sleep 1; pkill -9 -x rustdesk; true'; }
for v in nightly 1.2.3; do B=$(bin $v)
for t in "plain|:" "Xft.dpi 192 (KDE X11)|echo 'Xft.dpi: 192' | xrdb -merge" "XSETTINGS window scale 2 (GNOME/Xfce)|printf 'Gdk/WindowScalingFactor 2\nGdk/UnscaledDPI 98304\nXft/DPI 196608\n' > /tmp/xs.conf; (setsid xsettingsd -c /tmp/xs.conf >/dev/null 2>&1 &)"; do echo "##### $v main window, ${t%%|*}"; T=$(echo "$v-${t%%|*}" | tr -cd 'a-zA-Z0-9-' | cut -c1-24); conf ctl; ctl_x 2880x1800; bg openbox; c "xrdb -version >/dev/null 2>&1; ${t#*|}"; sleep 1; bg "exec $B > /tmp/ui.log 2>&1"; bg 'exec zenity --info --text "GTK window"'; sleep 22; geo; shot scale-main-$T; stop; done; done
echo "##### sessions: the host screen is 1024x768; how many controller pixels does it take?"
size() { # finds the white host terminal, 1 pixel exact, in the controller's picture
  convert $O/$1.png -format 'picture %wx%h\n' info:; convert $O/$1.png -fill black +opaque white -trim -format 'white area %wx%h%O\n' info:; }
hshot scale-host; size scale-host
for v in nightly 1.2.3; do B=$(bin $v); for s in 1 2; do for vs in original adaptive; do echo "##### $v session, window scale $s, $vs"; conf ctl; c "mkdir -p ~/.config/rustdesk/peers; echo 'view_style = \"$vs\"' > ~/.config/rustdesk/peers/$HIP.toml"; ctl_x 2880x1800; bg openbox; ENVS="-e GDK_SCALE=$s"; connect $B 28; c "W=\$(xdotool search --onlyvisible --name 'Remote Desktop' | tail -1); xdotool windowmove \$W 0 0 windowsize \$W 2880 1800; sleep 1; xdotool mousemove 2800 1700; sleep 4"; shot scale-$v-$s-$vs; size scale-$v-$s-$vs; ENVS=; stop; done; done; done
