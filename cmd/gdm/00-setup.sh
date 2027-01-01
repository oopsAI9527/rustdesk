host https://cloud-images.ubuntu.com/releases/resolute/release/ubuntu-26.04-server-cloudimg-amd64.img
pkgs ubuntu-desktop-minimal systemd-coredump gdb
vmcp rd.deb root@$G:/root/; vm 'DEBIAN_FRONTEND=noninteractive apt-get install -yq /root/rd.deb > /tmp/rd.log 2>&1; echo rustdesk=$?'
vmreboot 60; state; shot greeter0
rdopts; vmreboot 60; state; shot greeter1
