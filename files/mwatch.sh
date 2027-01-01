# who holds DRM master, sampled as fast as it goes (root)
D=$(ls -d /sys/kernel/debug/dri/0 /sys/kernel/debug/dri/* 2>/dev/null | head -1); p=
while :; do n=$(awk 'NR>1{print $1":"$2":"$4}' $D/clients 2>/dev/null | sort | uniq -c | awk '{print $2"x"$1}' | tr '\n' ' '); [ "$n" = "$p" ] || echo "$(date -u +%H:%M:%S.%3N) $n" >> /root/master.log; p=$n; done
