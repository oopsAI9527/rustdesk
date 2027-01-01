. files/cm.sh; . files/mainwin.sh; runner_host; mainwin_setup; coredumps
vm 'loginctl; systemctl stop rustdesk; sleep 1; pgrep -af rustdesk | cut -c1-90'
mw "eval '(setsid rustdesk > /tmp/gui.out 2>&1 &) ; sleep 12; list'"; shot gui0
for a in 10.77.0.1 10.77.0.11 10.77.0.12; do mw "eval '(setsid rustdesk --connect $a --password $RDPW >> /tmp/gui.out 2>&1 &) ; sleep 6'"; done; sleep 6
mw list; shot gui1; vm 'pgrep -u alice -af rustdesk | sed "s/--password.*//"; tail -5 /tmp/gui.out | cut -c1-200'
