. files/hand.sh
vm 'journalctl -b --no-pager -u cosmic-greeter -u cosmic-greeter-daemon | grep -v watcher | tail -25 | cut -c1-200; journalctl -b --no-pager | grep -iE "panick|segfault|core|assert" | tail | cut -c1-200'; coredumps
for i in 1 2 3; do BOOT=30 hand e$i c; done
