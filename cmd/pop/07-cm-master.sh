. files/cm.sh; vmreboot 30; watcher; login_q 40; state | grep -v "Name=root"
cmloop master 12 9
