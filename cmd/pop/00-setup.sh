host https://cloud-images.ubuntu.com/releases/noble/release/ubuntu-24.04-server-cloudimg-amd64.img
vmcp files/pop.asc root@$G:/etc/apt/keyrings/pop.asc
vmsh <<'X'
printf 'Types: deb\nURIs: https://apt.pop-os.org/release\nSuites: noble\nComponents: main\nSigned-By: /etc/apt/keyrings/pop.asc\n' > /etc/apt/sources.list.d/pop.sources
printf 'Package: *\nPin: release o=pop-os-release\nPin-Priority: 1001\n' > /etc/apt/preferences.d/pop
export DEBIAN_FRONTEND=noninteractive; apt-get update 2>&1 | tail -3
apt-get install -yq cosmic-session cosmic-greeter greetd libgl1-mesa-dri libegl-mesa0 pipewire wireplumber systemd-coredump gdb cosmic-term > /tmp/apt.log 2>&1; echo apt=$?; tail -3 /tmp/apt.log
dpkg -l cosmic-comp cosmic-greeter cosmic-session greetd libegl-mesa0 pipewire xdg-desktop-portal-cosmic | awk '/^ii/{print $2,$3}'
systemctl list-unit-files | grep -iE "greet|display-manager"; systemctl get-default; cat /etc/greetd/*.toml | head -40
X
vmcp rd.deb root@$G:/root/; vm 'DEBIAN_FRONTEND=noninteractive apt-get install -yq /root/rd.deb > /tmp/rd.log 2>&1; echo rustdesk=$?; systemctl set-default graphical.target'
vmreboot 45; state; shot greeter0
rdopts; vmreboot 45; state; shot greeter1
vm 'journalctl -b --no-pager | grep -iE "greet|cosmic" | tail -20 | cut -c1-220'
