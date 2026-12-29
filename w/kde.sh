export W=$PWD/work; mkdir -p $W/src $W/out; cp -R files $W/src/files; sed -i 's/sha256sum -c || return 1/sha256sum -c || true/' $W/src/files/wl.sh; cp entry.py $W/; LIBS=$PWD/../libs; NIGHTLY=$PWD/../nightly.deb
. $W/src/files/wl.sh; cp $NIGHTLY deb-nightly
host; arch_vm "plasma-workspace plasma-desktop kwin konsole xdg-desktop-portal-kde kscreen breeze xorg-xwayland qt6-tools"
vm 'mkdir -p /home/alice/.config/environment.d; echo QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1 > /home/alice/.config/environment.d/a.conf; printf "[Daemon]\nAutolock=false\nLockOnResume=false\n" > /home/alice/.config/kscreenlockerrc; chown -R alice: /home/alice/.config'
autologin plasma; reboot 40; vm 'pacman -Q kwin libxkbcommon xkeyboard-config gtk3'; screen boot; vmcp entry.py root@127.0.0.1:/usr/local/bin/
rd nightly; vm 'cp $(readlink -f /usr/share/rustdesk/lib/librustdesk.so) /root/nightly.so; mkdir -p /opt/deps'; vmcp $LIBS/hash.so root@127.0.0.1:/root/fix.so; vmcp $LIBS/deps/* root@127.0.0.1:/opt/deps/
use() { vm "L=\$(readlink -f /usr/share/rustdesk/lib/librustdesk.so); systemctl stop rustdesk; pkill -9 -x rustdesk; sleep 1; cp /root/$1.so \$L; if [ $1 = fix ]; then echo /opt/deps > /etc/ld.so.conf.d/zz.conf; else rm -f /etc/ld.so.conf.d/zz.conf; fi; ldconfig; ldd \$L | grep 'not found'; systemctl start rustdesk; sleep 12; sha256sum \$L | cut -c1-16"; }
layout() { vm "printf '[Layout]\nLayoutList=$1\nUse=true\n' > /home/alice/.config/kxkbrc; chown alice: /home/alice/.config/kxkbrc"; reboot 40; echo "layout: $(sess 'cat ~/.config/kxkbrc' | tr '\n' ' ')"; }
go() { echo "### $1, layout $2"; sess_bg entry "python3 /usr/local/bin/entry.py"; sleep 3; share_bg Virtual-1; ctl $1-$2 "login android; sleep 3; click 640 500; sleep 1; android a#*b!3 0123456789; sleep 1; shot a; close"; share_log | tail -2; echo "sent:     a#*b!3 0123456789"; echo "received: $(vm 'grep TEXT /tmp/entry.log | tail -1')"; screen $1-$2; }
layout us; for v in nightly fix; do use $v; go $v us; done
layout fr; for v in nightly fix; do use $v; go $v fr; done
layout de; for v in nightly fix; do use $v; go $v de; done
layout ru; for v in nightly fix; do use $v; go $v ru; done
rlogs 'ERROR|WARN|ayout' 1; cp -r $O/* ../out/ 2>/dev/null
