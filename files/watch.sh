# logs each change in the set of rustdesk processes and logind sessions
p=; while sleep 0.15; do n=$(ps -eo pid,user:20,args | grep -E "[r]ustdesk --(server|cm)" | grep -v sudo | awk '{print $1":"$2":"$4}' | tr '\n' ' '); [ "$n" = "$p" ] || echo "$(date -u +%H:%M:%S.%3N) $n" >> /root/watch.log; p=$n; done
