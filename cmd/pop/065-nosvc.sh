. files/early.sh; vm 'systemctl disable rustdesk'
early() { echo "##### $1 service off"; vmreboot 30; vm 'systemctl is-active rustdesk; rm -f /root/watch.log'; login_q_ ; shot $1-guest; diag 2>/dev/null | head -45; }
login_q_() { type_ $OSPW; mon "sendkey ret"; sleep 40; }
for i in 1 2 3 4 5 6; do early n$i; done
vm 'systemctl enable --now rustdesk'
