#!/bin/bash
# macOS, RustDesk in /Applications: what the root CLI management commands read and write under
# plain sudo, which keeps the caller's HOME, in four states of the root service.
#   base: the nightly build of master.
#   pr:   master with PR #17600 applied, built in this workflow. Its hook switches HOME to root's
#         for these commands only while the root service is installed (both launchd plists).
# States: no service with the app open, no service before the first launch, no service with a
# changed ID, the service installed, the documentation's macOS deployment script followed by the
# service install, the service installed and then removed as the app's "Stop service" does, and a
# profile that the nightly build's own sudo command damaged before the update to this build.
# usage: run.sh <RustDesk.app> <base|pr>
set -u
SRC_APP="$1"
V="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${RUNNER_TEMP:-/tmp}/rgate"
OUT="$WORK/out"
SUMMARY="$OUT/summary.txt"
mkdir -p "$WORK/logs" "$OUT"
[ -s "$HERE/logs.pub.pem" ] || { echo "missing logs.pub.pem"; exit 1; }
UID_=$(id -u)
APP=/Applications/RustDesk.app
BIN="$APP/Contents/MacOS/RustDesk"
SVC_LABEL=com.carriez.RustDesk_service
AGT_LABEL=com.carriez.RustDesk_server
DAEMON_PLIST=/Library/LaunchDaemons/$SVC_LABEL.plist
AGENT_PLIST=/Library/LaunchAgents/$AGT_LABEL.plist
USER_PREFS="$HOME/Library/Preferences/com.carriez.RustDesk"
ROOT_PREFS=/var/root/Library/Preferences/com.carriez.RustDesk
USER_LOGS="$HOME/Library/Logs/RustDesk"
ROOT_LOGS=/var/root/Library/Logs/RustDesk
SELF_PORT=18114
SELF_API="http://127.0.0.1:$SELF_PORT"
MOCK_LOG="$WORK/mock.jsonl"
# Throwaway values (AGENTS.md e2e rules); the token is never printed.
TOKEN="e2e$(openssl rand -hex 12)"
CFG="host=127.0.0.2,key=E2EKEY,api=$SELF_API,relay=127.0.0.2"
CFG3="host=127.0.0.3,key=E2EKEY3,api=$SELF_API,relay=127.0.0.3"
CUSTOM_ID=987654321
KEYS="direct-server whitelist enable-file-transfer custom-rendezvous-server key api-server"
PY=$(command -v python3)
echo "1970-01-01 00:00:00" >"$WORK/mark"

step() { echo; echo "=================== $(date +%T) $*"; }
say() { echo "$*" | tee -a "$SUMMARY"; }

# The administrator's command: plain sudo.
cli() { sudo "$BIN" "$@"; }

# An ed25519 key pair in the config's format (secret key = seed + public key, then the public key),
# so that "the user's key" exists before any command. ssh-keygen makes it; the unencrypted OpenSSH
# file holds the same 64 + 32 bytes.
keypair_line() {
  rm -f "$WORK/ed" "$WORK/ed.pub"
  ssh-keygen -q -t ed25519 -N '' -C e2e -f "$WORK/ed" || return 0
  "$PY" - "$WORK/ed" <<'EOF'
import base64, sys
b = base64.b64decode("".join(l for l in open(sys.argv[1]).read().splitlines() if not l.startswith("-----")))
m = b"\x00\x00\x00\x0bssh-ed25519\x00\x00\x00\x20"
i = b.rfind(m) + len(m)
pk, n, sk = b[i:i + 32], b[i + 32:i + 36], b[i + 36:i + 100]
if b.startswith(b"openssh-key-v1\x00") and n == b"\x00\x00\x00\x40" and sk[32:] == pk:
    ints = lambda x: ", ".join(str(c) for c in x)
    print("key_pair = [[%s], [%s]]" % (ints(sk), ints(pk)))
EOF
}

# write_user_prefs [id]
write_user_prefs() {
  mkdir -p "$USER_PREFS"
  {
    [ -n "${1:-}" ] && echo "id = '$1'"
    echo "password = '$(openssl rand -hex 12)'"
    keypair_line
  } >"$USER_PREFS/RustDesk.toml"
  {
    echo "[options]"
    echo "direct-server = 'Y'"
    echo "whitelist = '127.0.0.1'"
    echo "enable-file-transfer = 'N'"
    echo "custom-rendezvous-server = '127.0.0.1'"
    echo "relay-server = '127.0.0.1'"
    echo "api-server = '$SELF_API'"
  } >"$USER_PREFS/RustDesk2.toml"
  chmod 600 "$USER_PREFS"/RustDesk.toml "$USER_PREFS"/RustDesk2.toml
}

ipc_up() {
  "$PY" - "/tmp/RustDesk-$UID_/ipc" <<'EOF'
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(1)
try:
    s.connect(sys.argv[1])
    print("up")
except Exception:
    pass
EOF
}

wait_ipc() {
  local i
  for i in $(seq 1 60); do
    if [ "$(ipc_up)" = up ]; then
      echo "main IPC answers after ${i}s"
      return 0
    fi
    sleep 1
  done
  echo "main IPC does not answer after 60s"
  return 1
}

start_app() { open -n "$APP"; }

quit_app() {
  local i
  pkill -x RustDesk 2>/dev/null
  sudo pkill -x RustDesk 2>/dev/null
  for i in $(seq 1 20); do
    pgrep -x RustDesk >/dev/null || return 0
    sleep 0.5
  done
  sudo pkill -9 -x RustDesk 2>/dev/null
  sleep 1
}

# CP: how the two copies of the last install went.
CP=""
install_services() {
  sudo "$APP/Contents/MacOS/service" --write-plists
  # install.scpt, sh3 and sh4: the user's two files go over root's. It does not create root's
  # directory, so on a first install there may be nothing to copy into.
  CP="root's directory before the copy: $(sudo test -d "$ROOT_PREFS" && echo yes || echo no)"
  sudo cp -rf "$USER_PREFS/RustDesk.toml" "$ROOT_PREFS/" 2>/dev/null && CP="$CP, RustDesk.toml copied" || CP="$CP, RustDesk.toml not copied"
  sudo cp -rf "$USER_PREFS/RustDesk2.toml" "$ROOT_PREFS/" 2>/dev/null && CP="$CP, RustDesk2.toml copied" || CP="$CP, RustDesk2.toml not copied"
  sudo launchctl enable system/$SVC_LABEL 2>/dev/null
  sudo launchctl bootstrap system "$DAEMON_PLIST"
  launchctl bootstrap gui/"$UID_" "$AGENT_PLIST" 2>/dev/null ||
    sudo launchctl bootstrap gui/"$UID_" "$AGENT_PLIST"
}

wait_services() {
  local i
  for i in $(seq 1 60); do
    if [ -S /tmp/RustDesk-service/ipc_service ] && [ "$(ipc_up)" = up ]; then
      echo "service and server sockets ready after ${i}s"
      return 0
    fi
    sleep 1
  done
  echo "sockets not ready after 60s"
  return 1
}

restart_server() {
  launchctl kickstart -k gui/"$UID_"/$AGT_LABEL 2>/dev/null ||
    sudo launchctl kickstart -k gui/"$UID_"/$AGT_LABEL
}

logfiles() {
  sudo find "$USER_LOGS" "$ROOT_LOGS" -type f -name '*.log' 2>/dev/null | sort
}

mark() { date '+%Y-%m-%d %H:%M:%S' >"$WORK/mark"; }

# Lines logged since the last mark, by timestamp: flexi_logger renames the file at each start.
newlines() {
  local f m
  m=$(cat "$WORK/mark")
  logfiles | while read -r f; do
    sudo cat "$f" | awk -v m="$m" '/^\[/ { keep = substr($0, 2, 19) >= m } keep'
  done
}

load_errors() { newlines | grep -c 'Failed to load config'; }
sync_errors() { newlines | grep -cE 'Configuration sync rejected|sync config to root failed'; }

# save_logs <label>: keep this scenario's logs.
save_logs() {
  local d="$WORK/logs/$1"
  mkdir -p "$d"
  sudo cp -R "$USER_LOGS" "$d/user" 2>/dev/null
  sudo cp -R "$ROOT_LOGS" "$d/root" 2>/dev/null
  sudo chown -R "$UID_" "$d"
}

reset_all() {
  launchctl bootout gui/"$UID_"/$AGT_LABEL 2>/dev/null
  sudo launchctl bootout system/$SVC_LABEL 2>/dev/null
  sudo rm -f "$DAEMON_PLIST" "$AGENT_PLIST"
  quit_app
  sudo rm -rf "$ROOT_PREFS" "$USER_PREFS" /tmp/RustDesk-service "/tmp/RustDesk-$UID_"
  sudo rm -rf "$USER_LOGS" "$ROOT_LOGS"
  # Let launchd finish removing the jobs before a later bootstrap.
  sleep 3
}

# Selected options of a config directory's RustDesk2.toml.
opts_of() {
  local f="$1/RustDesk2.toml" k v out=""
  sudo test -f "$f" || { echo " (no file)"; return; }
  for k in $KEYS; do
    v=$(sudo cat "$f" | sed -n "s/^$k = ['\"]\(.*\)['\"]$/\1/p")
    out="$out $k=[$v]"
  done
  echo "$out"
}

owners() {
  local u r
  u="dir=$(/usr/bin/stat -f '%u' "$USER_PREFS" 2>/dev/null) $(cd "$USER_PREFS" 2>/dev/null && /usr/bin/stat -f '%N=%u:%Lp' RustDesk.toml RustDesk2.toml 2>/dev/null | tr '\n' ' ')"
  r=$(sudo sh -c "cd '$ROOT_PREFS' 2>/dev/null && /usr/bin/stat -f '%N=%u:%Lp' RustDesk.toml RustDesk2.toml 2>/dev/null" | tr '\n' ' ')
  echo "owners: user[$u] root[$r]"
}

plists() {
  echo "plists: daemon=$([ -e "$DAEMON_PLIST" ] && echo yes || echo no) agent=$([ -e "$AGENT_PLIST" ] && echo yes || echo no)"
}

# What the process behind the user's main IPC holds in memory, read over IPC by a root CLI that
# is given a new empty HOME each time. Where the build keeps that HOME (base always; pr without
# the service), the read touches neither profile, and without a peer the answer is empty instead
# of an earlier cached value. With the service installed, pr reads with root's HOME, as any root
# CLI command does there.
peek1() {
  local h v
  h=$(mktemp -d "$WORK/peek.XXXXXX")
  v=$(sudo env HOME="$h" "$BIN" --option "$1" 2>/dev/null | tail -1)
  sudo rm -rf "$h"
  echo "$v"
}

holds() {
  local k out=""
  for k in $KEYS; do
    out="$out $k=[$(peek1 "$k")]"
  done
  echo "$out"
}

mock_lines() { (wc -l <"$MOCK_LOG" 2>/dev/null || echo 0) | tr -d ' '; }

# mock_report <from-line>: where the two device API calls went since then.
mock_report() {
  tail -n +"$(($1 + 1))" "$MOCK_LOG" 2>/dev/null | "$PY" -c '
import json, sys
ev = [json.loads(l) for l in sys.stdin if l.strip()]
calls = [e for e in ev if e.get("ev") == "post" and e.get("path", "").startswith("/api/devices/")]
def fmt(srv):
    p = [e for e in calls if e["srv"] == srv]
    if not p:
        return "%s API: no request" % srv
    return "%s API: %s" % (srv, "; ".join("POST %s token_ok=%s" % (e["path"], e["token_ok"]) for e in p))
hello = any(e.get("ev") == "sni" and e.get("name") == "admin.rustdesk.com" for e in ev)
d = fmt("default")
if d.endswith("no request") and hello:
    d = "default API: TLS hello only, no request"
print(fmt("self-hosted") + " | " + d)
'
}

# mock_pk <from-line>: hash of the key in the last deploy call since then.
mock_pk() {
  tail -n +"$(($1 + 1))" "$MOCK_LOG" 2>/dev/null | "$PY" -c '
import json, sys
pk = ""
for l in sys.stdin:
    if l.strip():
        e = json.loads(l)
        if e.get("path") == "/api/devices/deploy" and e.get("pk_sha256"):
            pk = e["pk_sha256"]
print(pk)
'
}

# pk_of <config dir>: hash of the public key stored there, or nothing.
pk_of() {
  sudo cat "$1/RustDesk.toml" 2>/dev/null | "$PY" -c '
import hashlib, re, sys
m = re.search(r"key_pair\s*=\s*\[\s*\[([^\]]*)\]\s*,\s*\[([^\]]*)\]", sys.stdin.read(), re.S)
if m:
    pk = bytes(int(x) for x in m.group(2).replace("\n", " ").split(",") if x.strip())
    if pk:
        print(hashlib.sha256(pk).hexdigest())
'
}

# pw_of <config dir>: hash of the stored password line, or nothing. Only compared, never printed.
pw_of() {
  sudo cat "$1/RustDesk.toml" 2>/dev/null | grep '^password = ' | shasum -a 256 | cut -c1-16
}

same() {
  if [ -z "$1" ] || [ -z "$2" ]; then echo "n/a"; elif [ "$1" = "$2" ]; then echo yes; else echo no; fi
}

changed() {
  if [ -z "$1" ] || [ -z "$2" ]; then echo "n/a"; elif [ "$1" = "$2" ]; then echo no; else echo yes; fi
}

clean() { tail -1 | sed "s/$TOKEN/<token>/g" | cut -c1-160; }

# --assign, --config and --deploy in a given state.
# commands <label of the IPC peer>
commands() {
  local who=$1 n out upk ppk rpk
  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign             : output=[$out] | $(mock_report "$n") | $(owners)"

  out=$(cli --config "$CFG" 2>&1 | clean)
  sleep 3
  say "[$V] --config             : output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | $who holds:$(holds)"

  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign after config: output=[$out] | $(mock_report "$n")"

  n=$(mock_lines)
  upk=$(pk_of "$USER_PREFS")
  out=$(cli --deploy --token "$TOKEN" 2>&1 | clean)
  sleep 2
  ppk=$(mock_pk "$n")
  rpk=$(pk_of "$ROOT_PREFS")
  say "[$V] --deploy             : output=[$out] | $(mock_report "$n") | key sent is the user's: $(same "$ppk" "$upk") | key sent is the one in root's profile: $(same "$ppk" "$rpk") | $(owners)"
}

app_open() {
  step "[$V] no service, app open"
  reset_all
  write_user_prefs
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] == no root service, the app is open =="
  say "[$V] start                : user file:$(opts_of "$USER_PREFS") | $(owners) | app holds:$(holds)"
  commands app
  quit_app
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] app restarted        : user file:$(opts_of "$USER_PREFS") | $(owners) | app holds:$(holds) | load errors logged: $(load_errors)"
  save_logs "open-$V"
}

before_first_launch() {
  local out
  step "[$V] no service, no profile, nothing running"
  reset_all
  say "[$V] == no root service, no profile yet, nothing running =="
  out=$(cli --config "$CFG" 2>&1 | clean)
  say "[$V] --config             : output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners)"
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] first app start      : app holds:$(holds) | user file:$(opts_of "$USER_PREFS") | $(owners) | owner of the user's log directory: $(/usr/bin/stat -f '%u' "$USER_LOGS" 2>/dev/null) | load errors logged: $(load_errors)"
  save_logs "first-$V"
}

get_id_no_peer() {
  local id0 id1
  step "[$V] no service, nothing running, the user's ID was changed"
  reset_all
  write_user_prefs "$CUSTOM_ID"
  id0=$("$BIN" --get-id 2>/dev/null | tail -1)
  id1=$(cli --get-id 2>/dev/null | tail -1)
  say "[$V] == no root service, nothing running, the user's ID is a changed one =="
  say "[$V] --get-id             : the user's own --get-id gives the changed ID: $(same "$id0" "$CUSTOM_ID") | sudo --get-id gives it too: $(same "$id1" "$CUSTOM_ID") | $(owners)"
  save_logs "getid-$V"
}

installed() {
  local out id0 id1 upw rpw
  step "[$V] service installed"
  reset_all
  write_user_prefs
  mark
  install_services
  wait_services
  sleep 25
  say "[$V] == root service installed and synced =="
  say "[$V] start                : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | $(plists) | server holds:$(holds)"
  commands server
  sleep 5
  say "[$V] 5 s later            : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | sync errors logged: $(sync_errors)"

  out=$(cli --option whitelist 127.0.0.9 2>&1 | clean)
  sleep 5
  say "[$V] --option whitelist   : output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | server holds:$(holds)"

  upw=$(pw_of "$USER_PREFS")
  rpw=$(pw_of "$ROOT_PREFS")
  out=$(cli --password "e2e$(openssl rand -hex 10)" 2>&1 | clean)
  sleep 5
  say "[$V] --password           : output=[$out] | stored password changed in the user's file: $(changed "$upw" "$(pw_of "$USER_PREFS")") | in root's file: $(changed "$rpw" "$(pw_of "$ROOT_PREFS")") | $(owners)"

  id0=$("$BIN" --get-id 2>/dev/null | tail -1)
  id1=$(cli --get-id 2>/dev/null | tail -1)
  say "[$V] --get-id             : sudo --get-id equals the user's own: $(same "$id1" "$id0") | $(owners)"

  mark
  restart_server
  sleep 5
  wait_services
  sleep 25
  say "[$V] server restarted     : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | server holds:$(holds) | load errors logged: $(load_errors) | sync errors logged: $(sync_errors)"
  save_logs "installed-$V"
}

# has_pw <config dir>: whether a permanent password is stored there.
has_pw() {
  if sudo cat "$1/RustDesk.toml" 2>/dev/null | grep -qE "^password = ['\"].+['\"]"; then echo yes; else echo no; fi
}

app_uid() { ps -axo uid=,comm= | awk '$2 == "/Applications/RustDesk.app/Contents/MacOS/RustDesk" { print $1; exit }'; }

# The RustDesk lines of the macOS script in the client deployment documentation, in its order and
# without added waits. The script runs itself through `exec sudo bash "$0"`, so root runs them with
# the caller's HOME. Its download and copy to /Applications are already done here.
doc_script() {
  local out n
  step "[$V] the documentation's deployment script on a Mac without a profile"
  reset_all
  say "[$V] == the documentation's macOS deployment script on a Mac without a profile, then the service installed =="
  # Output goes to a file: a command substitution would wait for the background server's pipe.
  sudo env PW="e2e$(openssl rand -hex 6)" CFG="$CFG" bash -c '
    cd /Applications/RustDesk.app/Contents/MacOS/
    rustdesk_id=$(./RustDesk --get-id)
    ./RustDesk --server &
    /Applications/RustDesk.app/Contents/MacOS/RustDesk --password $PW &> /dev/null
    /Applications/RustDesk.app/Contents/MacOS/RustDesk --config $CFG
    rdpid=$(pgrep RustDesk)
    kill $rdpid &> /dev/null
    if [ -n "$rustdesk_id" ]; then echo "an ID was printed"; else echo "Failed to get RustDesk ID."; fi
  ' >"$WORK/doc.out" 2>&1
  out=$(clean <"$WORK/doc.out")
  sleep 3
  say "[$V] script done          : output=[$out] | RustDesk processes left: $(pgrep -x RustDesk | wc -l | tr -d ' ') | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | owner of the user's log directory: $(/usr/bin/stat -f '%u' "$USER_LOGS" 2>/dev/null) | password stored in the user's file: $(has_pw "$USER_PREFS")"
  # "Please complete install on GUI, launching RustDesk now."
  mark
  sudo open -n "$APP"
  wait_ipc
  sleep 8
  say "[$V] app launched by it   : app runs as uid $(app_uid) | app holds:$(holds) | user file:$(opts_of "$USER_PREFS") | $(owners) | load errors logged: $(load_errors)"
  quit_app
  # The app's Install button: install.scpt copies the user's two files over root's.
  mark
  install_services
  wait_services
  sleep 25
  say "[$V] service installed    : $CP | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | password stored in root's file: $(has_pw "$ROOT_PREFS") | server holds:$(holds)"
  mark
  restart_server
  sleep 5
  wait_services
  sleep 25
  say "[$V] server restarted     : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | server holds:$(holds)"
  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign             : output=[$out] | $(mock_report "$n")"
  save_logs "doc-$V-$(date +%H%M%S)"
}

# The user's own file gets the option the app stores after its uninstall script.
set_stop_service() {
  "$PY" - "$USER_PREFS/RustDesk2.toml" <<'EOF'
import sys
p = sys.argv[1]
s = open(p).read()
if "stop-service" not in s and "[options]\n" in s:
    open(p, "w").write(s.replace("[options]\n", "[options]\nstop-service = 'Y'\n", 1))
EOF
}

stopped() {
  local out
  step "[$V] service installed, then removed as Stop service does"
  reset_all
  write_user_prefs
  mark
  install_services
  wait_services
  sleep 25
  KEYS="$KEYS stop-service"
  say "[$V] == service installed and synced, then removed as the app's Stop service does; root's profile stays =="
  say "[$V] installed            : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | $(plists)"
  # uninstall.scpt, then what the app does after it.
  sudo launchctl unload -w "$DAEMON_PLIST"
  sudo /bin/rm "$DAEMON_PLIST"
  sudo /bin/rm "$AGENT_PLIST"
  launchctl remove "$AGT_LABEL"
  quit_app
  set_stop_service
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] stopped, app open    : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | $(plists) | app holds:$(holds)"
  out=$(cli --config "$CFG3" 2>&1 | clean)
  sleep 3
  say "[$V] --config             : output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | app holds:$(holds)"
  save_logs "stopped-$V"
}

# The nightly build of master, for the scenario that starts on its behaviour. The base variant is
# that build already.
OLD_APP=""
get_old_app() {
  local a=rustdesk-1.5.5-aarch64.dmg
  local sum=a62f5b8cf3a47ae1cfe9cda767ec381f48e59358dbc645e7e3e09fc47f3139c2
  if [ "$V" = base ]; then
    OLD_APP="$SRC_APP"
    return 0
  fi
  OLD_APP="$WORK/old/RustDesk.app"
  [ -x "$OLD_APP/Contents/MacOS/RustDesk" ] && return 0
  mkdir -p "$WORK/old" "$WORK/dl"
  curl -fsSL --max-time 300 -o "$WORK/dl/$a" "https://github.com/rustdesk/rustdesk/releases/download/nightly/$a" || return 1
  echo "$sum  $WORK/dl/$a" | shasum -a 256 -c - >/dev/null || return 1
  hdiutil attach -nobrowse -readonly -mountpoint "$WORK/mnt" "$WORK/dl/$a" >/dev/null || return 1
  ditto "$WORK/mnt/RustDesk.app" "$OLD_APP"
  hdiutil detach "$WORK/mnt" >/dev/null
  [ -x "$OLD_APP/Contents/MacOS/RustDesk" ]
}

# put_app <app>: replace the bundle in /Applications. With the service installed, both jobs are
# stopped first, the plists are written again by the new build and both jobs are started, as an
# update does.
put_app() {
  local svc=no i
  [ -e "$DAEMON_PLIST" ] && svc=yes
  if [ "$svc" = yes ]; then
    launchctl bootout gui/"$UID_"/$AGT_LABEL 2>/dev/null
    sudo launchctl bootout system/$SVC_LABEL 2>/dev/null
  fi
  quit_app
  rm -rf "$APP" 2>/dev/null || sudo rm -rf "$APP"
  ditto "$1" "$APP"
  if [ "$svc" = yes ]; then
    sleep 3
    sudo "$APP/Contents/MacOS/service" --write-plists
    # launchd may still be removing the old jobs.
    for i in 1 2 3 4; do
      sudo launchctl bootstrap system "$DAEMON_PLIST" 2>/dev/null
      sudo launchctl print system/$SVC_LABEL >/dev/null 2>&1 && break
      sleep 3
    done
    for i in 1 2 3 4; do
      launchctl bootstrap gui/"$UID_" "$AGENT_PLIST" 2>/dev/null
      launchctl print gui/"$UID_"/$AGT_LABEL >/dev/null 2>&1 && break
      sleep 3
    done
  fi
}

app_version() { "$BIN" --version 2>/dev/null | tail -1; }
app_built() { "$BIN" --build-date 2>/dev/null | tail -1; }

# The user's first settings without an API server, so that root's copy has none either.
drop_api_server() {
  "$PY" - "$USER_PREFS/RustDesk2.toml" <<'EOF'
import sys
p = sys.argv[1]
s = [l for l in open(p).read().splitlines(True) if not l.startswith("api-server = ")]
open(p, "w").write("".join(s))
EOF
}

# A Mac with the service on which the nightly build's `sudo RustDesk --option` already made the
# user's RustDesk2.toml root-owned, and on which two settings were made after that; then the update
# to this build, the commands in that state, and a repair.
# damaged <owner|copy>: the repair gives the user's files back; `copy` first puts the user's
# RustDesk2.toml over root's.
damaged() {
  local rec=$1 out out2 n upw rpw
  step "[$V] profile damaged under the nightly build, then this build; repair: $rec"
  if ! get_old_app; then
    say "[$V] == damaged profile ($rec): the nightly build could not be fetched, not run =="
    return 0
  fi
  reset_all
  put_app "$OLD_APP"
  KEYS="whitelist api-server enable-file-transfer custom-rendezvous-server"
  write_user_prefs
  drop_api_server
  mark
  install_services
  wait_services
  sleep 25
  say "[$V] == a profile the nightly build's sudo command damaged, then updated to this build; repair: $rec =="
  say "[$V] nightly, installed   : build date $(app_built) | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners)"

  out=$(cli --option enable-file-transfer Y 2>&1 | clean)
  sleep 3
  say "[$V] nightly: sudo --option enable-file-transfer Y: output=[$out] | $(owners) | root file:$(opts_of "$ROOT_PREFS")"
  mark
  restart_server
  sleep 5
  wait_services
  sleep 25
  say "[$V] nightly: server restarted: load errors logged: $(load_errors) | sync errors logged: $(sync_errors) | server holds:$(holds)"

  out=$(cli --option whitelist 127.0.0.9 2>&1 | clean)
  out2=$(cli --option api-server "$SELF_API" 2>&1 | clean)
  sleep 3
  say "[$V] nightly: sudo --option whitelist 127.0.0.9 and --option api-server <self-hosted>: output=[$out][$out2] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | server holds:$(holds)"

  mark
  put_app "$SRC_APP"
  wait_services
  sleep 25
  say "[$V] updated to this build: build date $(app_built) | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | load errors logged: $(load_errors) | sync errors logged: $(sync_errors)"

  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign             : output=[$out] | $(mock_report "$n") | $(owners)"
  # Only in the first run: the read caches what the server holds, which on the nightly build
  # rewrites the user's file and would leave the `copy` repair nothing to keep.
  if [ "$rec" = owner ]; then
    out=$(cli --option whitelist 2>&1 | clean)
    say "[$V] --option whitelist   : prints [$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS")"
  fi
  out=$(cli --password "e2e$(openssl rand -hex 10)" 2>&1 | clean)
  say "[$V] --password           : output=[$out] | $(owners) | server holds:$(holds)"

  if [ "$rec" = copy ]; then
    sudo cp -f "$USER_PREFS/RustDesk2.toml" "$ROOT_PREFS/RustDesk2.toml"
  fi
  sudo chown "$(id -un)" "$USER_PREFS"/RustDesk*.toml
  mark
  sudo launchctl kickstart -k system/$SVC_LABEL
  sleep 3
  restart_server
  sleep 5
  wait_services
  sleep 25
  say "[$V] repaired ($rec)$([ "$rec" = copy ] && echo ": the user's RustDesk2.toml copied over root's,") owner given back, service and server restarted: user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | load errors logged: $(load_errors) | sync errors logged: $(sync_errors) | server holds:$(holds)"

  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign             : output=[$out] | $(mock_report "$n")"
  upw=$(pw_of "$USER_PREFS")
  rpw=$(pw_of "$ROOT_PREFS")
  out=$(cli --password "e2e$(openssl rand -hex 10)" 2>&1 | clean)
  sleep 5
  say "[$V] --password           : output=[$out] | stored password changed in the user's file: $(changed "$upw" "$(pw_of "$USER_PREFS")") | in root's file: $(changed "$rpw" "$(pw_of "$ROOT_PREFS")")"
  out=$(cli --option whitelist 127.0.0.8 2>&1 | clean)
  sleep 5
  say "[$V] --option whitelist 127.0.0.8: output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners)"
  mark
  restart_server
  sleep 5
  wait_services
  sleep 25
  say "[$V] server restarted     : user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | server holds:$(holds) | load errors logged: $(load_errors) | sync errors logged: $(sync_errors)"
  save_logs "damaged-$rec-$V"
}

# A healthy user profile, the service installed for the first time, and --assign and --deploy at
# once: whether root's copy is there yet when these commands read it.
first_install() {
  local out n t0 i upk ppk
  step "[$V] first install, then --assign and --deploy at once"
  reset_all
  write_user_prefs
  say "[$V] == the service installed for the first time over a healthy profile, commands at once =="
  t0=$("$PY" -c 'import time; print(time.time())')
  install_services
  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign at once     : $CP | output=[$out] | $(mock_report "$n")"
  n=$(mock_lines)
  upk=$(pk_of "$USER_PREFS")
  out=$(cli --deploy --token "$TOKEN" 2>&1 | clean)
  ppk=$(mock_pk "$n")
  say "[$V] --deploy next        : output=[$out] | $(mock_report "$n") | key sent is the user's: $(same "$ppk" "$upk")"
  for i in $(seq 1 120); do
    sudo grep -q '^api-server = ' "$ROOT_PREFS/RustDesk2.toml" 2>/dev/null && break
    sleep 0.25
  done
  say "[$V] root's copy has the user's API server $("$PY" -c "import time; print('%.1f' % (time.time() - $t0))") s after the install began | root file:$(opts_of "$ROOT_PREFS") | $(owners)"
  wait_services
  sleep 10
  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign later       : output=[$out] | $(mock_report "$n")"
  save_logs "first-install-$V"
}

# No service, the app open, a changed ID and a stored key pair; `sudo RustDesk --password`, then
# the app started again.
no_service_password() {
  local out upk upw
  step "[$V] no service, app open, --password"
  reset_all
  write_user_prefs "$CUSTOM_ID"
  start_app
  wait_ipc
  sleep 8
  say "[$V] == no root service, the app is open: --password =="
  upk=$(pk_of "$USER_PREFS")
  upw=$(pw_of "$USER_PREFS")
  out=$(cli --password "e2e$(openssl rand -hex 10)" 2>&1 | clean)
  sleep 2
  say "[$V] --password           : output=[$out] | stored password changed in the user's file: $(changed "$upw" "$(pw_of "$USER_PREFS")") | $(owners)"
  upw=$(pw_of "$USER_PREFS")
  quit_app
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] app restarted        : $(owners) | load errors logged: $(load_errors) | the changed ID is still used: $(same "$("$BIN" --get-id 2>/dev/null | tail -1)" "$CUSTOM_ID") | key pair in the file changed: $(changed "$upk" "$(pk_of "$USER_PREFS")") | password in the file changed: $(changed "$upw" "$(pw_of "$USER_PREFS")"), present: $(has_pw "$USER_PREFS")"
  save_logs "nosvc-password-$V"
}

# The service installed and synced, then both jobs unloaded with `launchctl bootout` while the
# plists stay, and two settings changed in the user's profile after that, so root's copy is old.
jobs_unloaded() {
  local out n
  step "[$V] plists present, jobs unloaded, settings changed since"
  reset_all
  write_user_prefs
  drop_api_server
  mark
  install_services
  wait_services
  sleep 25
  say "[$V] == service installed and synced, both jobs unloaded with the plists left, then two settings changed in the user's profile =="
  launchctl bootout gui/"$UID_"/$AGT_LABEL 2>/dev/null
  sudo launchctl bootout system/$SVC_LABEL 2>/dev/null
  quit_app
  sleep 2
  "$PY" - "$USER_PREFS/RustDesk2.toml" "$SELF_API" <<'EOF'
import re, sys
p, api = sys.argv[1:3]
s = open(p).read()
s = re.sub(r"(?m)^whitelist = .*$", "whitelist = '127.0.0.9'", s)
s = s.replace("[options]\n", "[options]\napi-server = '%s'\n" % api, 1)
open(p, "w").write(s)
EOF
  start_app
  wait_ipc
  sleep 8
  say "[$V] app open             : $(plists) | daemon loaded: $(sudo launchctl print system/$SVC_LABEL >/dev/null 2>&1 && echo yes || echo no), agent loaded: $(launchctl print gui/"$UID_"/$AGT_LABEL >/dev/null 2>&1 && echo yes || echo no) | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | app holds:$(holds)"
  n=$(mock_lines)
  out=$(cli --assign --token "$TOKEN" --user_name e2e 2>&1 | clean)
  say "[$V] --assign             : output=[$out] | $(mock_report "$n") | $(owners)"
  out=$(cli --config "$CFG" 2>&1 | clean)
  sleep 3
  say "[$V] --config             : output=[$out] | user file:$(opts_of "$USER_PREFS") | root file:$(opts_of "$ROOT_PREFS") | $(owners) | app holds:$(holds)"
  quit_app
  mark
  start_app
  wait_ipc
  sleep 8
  say "[$V] app restarted        : user file:$(opts_of "$USER_PREFS") | $(owners) | app holds:$(holds) | load errors logged: $(load_errors)"
  save_logs "unloaded-$V"
}

damaged_owner() { damaged owner; }
damaged_copy() { damaged copy; }

# Local check of the helpers only.
[ "${RGATE_LIB_ONLY:-}" = 1 ] && return 0

step "environment ($V)"
sw_vers
echo "uid=$UID_ user=$(id -un) console owner uid=$(/usr/bin/stat -f '%u' /dev/console)"
echo "python: $("$PY" --version 2>&1)"
ditto "$SRC_APP" "$APP"
say "[$V] app: version $("$BIN" --version 2>/dev/null | tail -1), build date $("$BIN" --build-date 2>/dev/null | tail -1); macOS $(sw_vers -productVersion) $(uname -m)"
say "[$V] HOME under plain sudo: $(sudo sh -c 'echo $HOME')"

step "mock API servers; the default API host points at this machine"
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$WORK/tls.key" -out "$WORK/tls.crt" -days 2 \
  -subj "/CN=admin.rustdesk.com" >/dev/null 2>&1
printf '127.0.0.1 admin.rustdesk.com\n::1 admin.rustdesk.com\n' | sudo tee -a /etc/hosts >/dev/null
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder 2>/dev/null
: >"$MOCK_LOG"
sudo "$PY" "$HERE/mock.py" "$MOCK_LOG" "$TOKEN" "$SELF_PORT" 443 "$WORK/tls.crt" "$WORK/tls.key" >"$WORK/mock.out" 2>&1 &
MOCK_PID=$!
sleep 3
RES=$("$PY" -c '
import socket
a = sorted(set(i[4][0] for i in socket.getaddrinfo("admin.rustdesk.com", 443)))
print("loopback" if a and all(x in ("127.0.0.1", "::1") for x in a) else "NOT-LOOPBACK " + ",".join(a))
')
echo "admin.rustdesk.com resolves to: $RES"
if [ "$RES" != loopback ]; then
  echo "the default API host is not redirected; stopping before any request could leave the runner"
  exit 1
fi
curl -s -o /dev/null -w 'self-hosted mock: HTTP %{http_code}\n' "$SELF_API/"
curl -sk -o /dev/null -w 'default mock: HTTP %{http_code}\n' https://admin.rustdesk.com/
grep -c '"ready"' "$MOCK_LOG" >/dev/null || { echo "mock did not start"; exit 1; }

# A line `only: <scenarios>` in RERUN limits the run to those. In subshells, so that one
# scenario's variables do not reach the next.
ONLY=$(sed -n 's/^only: //p' "$HERE/RERUN" 2>/dev/null)
for s in ${ONLY:-app_open before_first_launch get_id_no_peer installed doc_script stopped damaged_owner damaged_copy first_install no_service_password jobs_unloaded}; do
  ("$s")
done
reset_all
sudo kill "$MOCK_PID" 2>/dev/null

step "pack the logs (encrypted)"
cp "$MOCK_LOG" "$WORK/mock.out" "$WORK/logs/"
tar -C "$WORK" -cf "$WORK/logs.tar" logs
openssl rand -hex 32 >"$WORK/k"
openssl enc -aes-256-cbc -pbkdf2 -salt -pass file:"$WORK/k" -in "$WORK/logs.tar" -out "$OUT/logs.tar.enc"
openssl pkeyutl -encrypt -pubin -inkey "$HERE/logs.pub.pem" -in "$WORK/k" -out "$OUT/logs.key.enc"
rm -f "$WORK/k" "$WORK/logs.tar"
echo
cat "$SUMMARY"
