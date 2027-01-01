# cmloop <tag> <n> <hold seconds>: n sessions against the running desktop, with a look at --cm in every one
cat > $W/py/cmloop.py <<'P'
import sys, time, subprocess, os, rd
n, hold = int(sys.argv[1]), float(sys.argv[2])
S = ['ssh', '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=/dev/null', '-o', 'LogLevel=ERROR', '-i', os.environ['W'] + '/vmkey', 'root@' + os.environ['RD_HOST']]
cm = lambda: subprocess.run(S + ['ps -eo pid,etimes,args | grep -E "rustdesk --cm$" | grep -v sudo | awk \'{print $1"("$2"s)"}\' | tr "\\n" " "'], capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout.strip()
for i in range(1, n + 1):
    try:
        c = rd.Conn(); c.log_in(kind=os.environ.get('KIND', 'desktop'))
        t = time.time(); e = c.hold(3); a = cm(); e = e or c.hold(hold); b = cm(); c.close()
        time.sleep(float(os.environ.get('GAP', '4'))); print('session %2d cm after 3 s: %-14s at the end: %-14s 4 s later: %-10s host ended it: %s' % (i, a or '-', b or '-', cm() or '-', e), flush=True)
    except Exception as x:
        print('session', i, 'failed', repr(x)[:160], flush=True); time.sleep(5)
P
crash() {
  vmsh <<'X'
echo "-- coredumps"; coredumpctl list --no-pager 2>/dev/null | tail -15
for p in $(coredumpctl list --no-pager 2>/dev/null | grep -E "rustdesk" | awk '{for(i=1;i<=NF;i++) if($i ~ /^(SIG|[0-9]+$)/){print $i; break}}' | tail -3); do echo "== $p"; coredumpctl info $p --no-pager 2>/dev/null | grep -vE "^ +(Boot|Machine|Hostname|Storage|Owner)" | head -60 | cut -c1-170; done
X
}
cmloop() {
  T1=$(vm 'date "+%F %T"'); echo "##### $1: $2 sessions, $3 s each; $(vm 'rpm -q rustdesk 2>/dev/null || dpkg-query -W rustdesk')"
  W=$W PYTHONPATH=$W/py python3 $W/py/cmloop.py $2 $3; shot $1
  vm "journalctl --no-pager -o short --since '$T1' | grep -iE 'rustdesk|libepoxy|flutter|Gtk|Gdk|egl' | grep -vE 'pam_unix|COMMAND=|systemd-logind|USER_|CRED_|audit|/src/server|hwcodec' | sed -E 's/rustdesk\[[0-9]+\]/rustdesk/' | cut -d' ' -f5- | sort | uniq -c | sort -rn | head -25 | cut -c1-230"
  for l in $(vm "find /home/alice/.local/share/logs/RustDesk -name '*.log' -path '*cm*'"); do echo "-- $l"; vm "tail -8 $l | cut -c1-200"; done
  vm "grep -hE 'ipc to connection manager exit|connection manager' \$(find /home/alice/.local/share/logs/RustDesk/server -name '*.log') | cut -c36- | sort | uniq -c | sort -rn | head -8 | cut -c1-200"
  crash
}
login_q() { for k in $QPRE; do mon "sendkey $k"; sleep 2; done; type_ $OSPW; mon "sendkey ret"; sleep ${1:-40}; }
old151() { # unattended-wayland build of 1.5.1
  curl -fsSLo old.deb https://github.com/rustdesk/rustdesk/releases/download/1.5.1/rustdesk-${2:-unattended-wayland-}1.5.1-x86_64.deb; sha256sum old.deb; vmcp old.deb root@$G:/root/; vm 'DEBIAN_FRONTEND=noninteractive apt-get install -yq --allow-downgrades /root/old.deb > /tmp/old.log 2>&1; echo install=$?'
}
