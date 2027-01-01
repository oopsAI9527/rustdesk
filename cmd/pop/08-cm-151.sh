. files/cm.sh; old151; vm 'grep -E "drm|unattended|wayland" /root/.config/rustdesk/RustDesk2.toml'; vmreboot 30; watcher; login_q 40; state | grep -v "Name=root"
cmloop v151 12 9
vm 'DEBIAN_FRONTEND=noninteractive apt-get install -yq /root/rd.deb > /tmp/rd.log 2>&1; echo master again=$?; dpkg-query -W rustdesk'
