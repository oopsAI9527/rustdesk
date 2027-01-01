. files/hand.sh
shot now; state; vm 'tail -30 /root/watch.log; for f in $(find /home/alice/.local/share/logs /home/alice/.local -name "*.log" 2>/dev/null | sort -u); do echo "== $f"; tail -25 $f | cut -c1-220; done'
coredumps
GW=15 hand d1 c
