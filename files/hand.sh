# hand <tag> <q|c|m>: client at the greeter, alice logs in (q: keyboard of the computer, c: typed in the client, m: as c with the pointer moving all the time)
cl_type() { export DISPLAY=:1; xdotool mousemove 640 ${CLICKY:-512}; sleep 0.3; [ -n "$PRE" ] && for k in $PRE; do xdotool key $k; sleep 2; done; xdotool type --delay 120 "$OSPW"; sleep 0.5; xdotool key Return; }
mover() { export DISPLAY=:1; while sleep 0.02; do xdotool mousemove $((500+RANDOM%280)) $((400+RANDOM%200)); done; }
hand() {
  local t=$1 m=$2; echo "##### $t mode=$m"
  if [ -n "$BOOT" ]; then vmreboot $BOOT; watcher; else vm 'loginctl terminate-user alice 2>/dev/null; sleep 1; true'; sleep ${GW:-20}; fi
  [ -n "$QWAKE" ] && mon "sendkey shift"
  sudo timeout 200 tcpdump -l -i tap0 -nn -tttt 'tcp port 21118 and (tcp[tcpflags] & (tcp-rst|tcp-fin|tcp-syn) != 0)' > $W/td.txt 2>/dev/null &
  client; sleep 22; cshot $t-0-greeter
  local mp=; [ $m = m ] && { mover & mp=$!; }
  echo "login at $(date -u +%T)"
  if [ $m = q ]; then for k in $QPRE; do mon "sendkey $k"; sleep 2; done; type_ $OSPW; mon "sendkey ret"; else cl_type; fi
  for s in 6 8 12 25; do sleep $s; cshot $t-after$s; done
  [ -n "$mp" ] && kill $mp
  shot $t-guest; state | grep -v "Name=root"
  echo "-- client log"; clog 25; grep -aE "relay|msgbox|closed" $W/client.out | head -5
  echo "-- tcp"; sed -E 's/^[0-9-]+ //; s/win.*//; s/seq [0-9:]+,?//' $W/td.txt | tail -30
  echo "-- guest processes"; vm "tail -12 /root/watch.log"
  client_stop; sudo pkill tcpdump; true
}
