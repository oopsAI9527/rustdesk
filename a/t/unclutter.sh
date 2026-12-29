. $W/src/t/pre.sh; pair awesome unclutter unclutter-xfixes; old 1.2.3 rustdesk-1.2.3-x86_64.deb
cr 'dpkg -l unclutter unclutter-xfixes | tail -2 | cut -c1-80; ls -l /usr/bin/unclutter* /etc/alternatives/unclutter* 2>/dev/null'
typ() { hmark "$1"; c 'for k in a b c; do xdotool key $k; sleep 0.3; done; sleep 0.7'; hkeys; }
for v in nightly 1.2.3; do for u in none classic xfixes; do echo "##### $v, unclutter: $u"; host_run; conf ctl; ctl_x 1280x800; bg awesome; sleep 2
case $u in classic) bg "exec \$(ls /usr/bin/unclutter.unclutter /usr/bin/unclutter-classic /usr/bin/unclutter 2>/dev/null | head -1) -idle 2 -root";; xfixes) bg "exec \$(ls /usr/bin/unclutter-xfixes 2>/dev/null | head -1) --timeout 2";; esac
connect $(bin $v) 25; c 'pgrep -a unclutter; xdotool mousemove 500 400; sleep 0.3; xdotool mousemove 520 420; sleep 0.5'; typ "right after moving"; sleep 10; typ "10 s idle"; c 'xdotool mousemove 540 430; sleep 0.5'; typ "after a wiggle"; done; done; shot unclutter
