O=$PWD/out; mkdir -p $O pkg py; export RD_PW=$(openssl rand -hex 8) OUT=$O
sudo apt-get update -q >/dev/null; sudo apt-get install -yq --no-install-recommends imagemagick ffmpeg python3-protobuf protobuf-compiler >/dev/null 2>&1
cp files/*.py files/message.proto py/; (cd py; protoc --python_out=. message.proto)
A=x86_64; [ "$(uname -m)" = aarch64 ] && A=aarch64
get() { # get <version> [suffix]
  local v=$1 s=${2:-$A.deb}; local n=$v; [ $v = nightly ] && n=1.5.5
  curl -fsSLo pkg/$v.${s##*.} https://github.com/rustdesk/rustdesk/releases/download/$v/rustdesk-$n-$s && sha256sum pkg/$v.${s##*.}; }
start() { docker pull -q $1; docker rm -f box >/dev/null 2>&1; docker run -d --name box --init --cap-add SYS_PTRACE --security-opt seccomp=unconfined --shm-size 1g -v $PWD:/w:ro $DOCKER $1 sleep infinity >/dev/null; docker exec box sh -c '. /etc/os-release; echo "#### $PRETTY_NAME"'; IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' box); export RD_HOST=$IP; }
r() { docker exec -u root -e RD_PW box bash /w/files/box.sh "$@"; }
u() { docker exec -u u box bash /w/files/box.sh "$@"; }
ux() { docker exec -d -u u -e DISPLAY=${D:-:87} box bash -c "$1"; }
shot() { docker cp box:/fb/Xvfb_screen${2:-0} /tmp/s.xwd >/dev/null 2>&1 && convert xwd:/tmp/s.xwd $O/$1.png && echo "  host screen $1: $(identify -format '%wx%h %k colours' $O/$1.png)"; }
py() { ( cd py; timeout 200 python3 "$@" 2>&1 ); }
UB="libpulse0 libpulse-mainloop-glib0 libvdpau1 xvfb xterm dbus-x11 procps libgl1-mesa-dri libegl1 libgles2 sudo xclip openbox xdotool x11-xserver-utils x11-utils xauth libgtk-3-0 libxdo3 libasound2t64 libva2 libva-drm2 libva-x11-2 libgstreamer-plugins-base1.0-0 gstreamer1.0-pipewire libayatana-appindicator3-1 curl"
