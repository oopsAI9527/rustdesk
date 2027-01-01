# close the main window of a real client with sessions open, several times; the client runs in alice's Plasma session and connects to the machine itself and to the runner-side fake ports
. files/cm.sh
cat > /tmp/mainclose.sh <<'X'
U=$(pgrep -u alice -f plasmashell | head -1); tr '\0' '\n' < /proc/$U/environ | grep -E '^(DISPLAY|WAYLAND_DISPLAY|XAUTHORITY|XDG_|DBUS_SESSION|HOME|PATH|LANG|QT_|KDE_|GDK)' | sed "s/=\(.*\)/='\1'/; s/^/export /" > /tmp/env.sh; cat /tmp/env.sh | cut -c1-120
X
vmcp /tmp/mainclose.sh root@$G:/tmp/; vm 'bash /tmp/mainclose.sh'
