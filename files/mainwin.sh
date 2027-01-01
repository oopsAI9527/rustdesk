# a real host on the runner (three addresses), a real client with main window in alice's Plasma session
runner_host() {
  xv; sudo ip addr add 10.77.0.11/24 dev tap0 2>/dev/null; sudo ip addr add 10.77.0.12/24 dev tap0 2>/dev/null
  rm -rf $W/hh; mkdir -p $W/hh/.config/rustdesk
  printf "password = '%s'\nkey_confirmed = true\n" $RDPW > $W/hh/.config/rustdesk/RustDesk.toml
  printf "rendezvous_server = '127.0.0.1:21116'\n[options]\ndirect-server = 'Y'\ncustom-rendezvous-server = '127.0.0.1'\nverification-method = 'use-permanent-password'\napprove-mode = 'password'\n" > $W/hh/.config/rustdesk/RustDesk2.toml
  ( exec env -u RD_PW -u GH_TOKEN DISPLAY=:1 HOME=$W/hh XDG_RUNTIME_DIR=$W/hh XDG_SESSION_TYPE=x11 setsid dbus-run-session -- $W/cl/usr/share/rustdesk/rustdesk --server > $W/host.out 2>&1 ) & sleep 8; ss -ltnp | grep 21118 | cut -c1-90
}
mainwin_setup() {
  cat > /tmp/mw.sh <<'X'
. /tmp/env.sh; export $(cut -d= -f1 /tmp/env.sh | sed 's/^export //'); cd /home/alice
kw() { # kwin script text
  printf '%s' "$1" > /tmp/k.js; id=$(busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss /tmp/k.js k$RANDOM | awk '{print $2}'); busctl --user call org.kde.KWin /Scripting/Script$id org.kde.kwin.Script run >/dev/null; sleep 1; busctl --user call org.kde.KWin /Scripting/Script$id org.kde.kwin.Script stop >/dev/null; }
list() { T=$(date '+%F %T'); kw 'workspace.windowList().forEach(w=>{if((w.resourceClass+"").match(/rustdesk/i)) print("WIN|"+w.caption+"|"+w.frameGeometry.width+"x"+w.frameGeometry.height+"|"+w.hidden+"|"+w.minimized)})'; journalctl --user --since "$T" --no-pager 2>/dev/null | grep -o "WIN|.*"; journalctl --since "$T" --no-pager 2>/dev/null | grep -o "WIN|.*" | sort -u; }
closew() { kw "workspace.windowList().filter(w=>(w.resourceClass+'').match(/rustdesk/i) && (w.caption+'').match(/$1/)).slice(0,${2:-9}).forEach(w=>w.closeWindow())"; }
"$@"
X
  vmcp /tmp/mw.sh root@$G:/tmp/; vm 'chmod a+r /tmp/mw.sh /tmp/env.sh'
}
mw() { vm "runuser -u alice -- bash /tmp/mw.sh $*"; }
