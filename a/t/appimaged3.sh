. $W/src/t/pre.sh; runner_tools; get nightly rustdesk-1.5.5-x86_64.AppImage nightly.AppImage; get 1.2.3 rustdesk-1.2.3-x86_64.AppImage 1.2.3.AppImage; chmod +x $W/pkg/*.AppImage
curl -fsSL https://api.github.com/repos/probonopd/go-appimage/releases/tags/continuous | grep -oE 'https://[^"]*appimaged[^"]*x86_64.AppImage"' | tr -d '"' | head -1 | tee /tmp/u; curl -fsSLo $W/pkg/appimaged $(cat /tmp/u); chmod +x $W/pkg/appimaged; sha256sum $W/pkg/appimaged
mk ctl ubuntu:24.04; cr "$APT xvfb openbox xterm dbus-x11 dbus procps desktop-file-utils xdg-utils file libfuse2t64 fuse3 libglib2.0-bin shared-mime-info binutils squashfs-tools imagemagick notification-daemon >/tmp/apt.log 2>&1; echo apt=\$?"; base ctl :88

curl -fsSLo $W/pkg/ait https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage; chmod +x $W/pkg/ait; sha256sum $W/pkg/ait
# two repacked nightlies: the same tree without the Inkscape element, and with a PNG as .DirIcon
cd $W/pkg; ./nightly.AppImage --appimage-extract >/dev/null 2>&1; cp -a squashfs-root a; cp -a squashfs-root b; rm -rf squashfs-root
python3 - a/rustdesk.svg <<'P'
import re,sys
p=sys.argv[1]; s=open(p).read(); t=re.sub(r'<sodipodi:namedview\b.*?(/>|</sodipodi:namedview>)','',s,flags=re.S); print('namedview removed:', s!=t); open(p,'w').write(t)
P
sudo apt-get install -yq desktop-file-utils >/dev/null 2>&1; find b/usr/share/icons/hicolor -name 'rustdesk.*'; rm -f b/.DirIcon; cp b/usr/share/icons/hicolor/128x128/apps/rustdesk.png b/.DirIcon; file b/.DirIcon
for x in a b; do APPIMAGE_EXTRACT_AND_RUN=1 ARCH=x86_64 ./ait $x nightly-$x.AppImage 2>&1 | tail -3; chmod +x nightly-$x.AppImage; done; cd $W
for v in nightly nightly-a nightly-b; do echo "############ $v"; cr 'pkill -f appimaged; true'; c 'rm -rf ~/Applications ~/.local/share/applications ~/.local/share/icons ~/.cache/thumbnails; mkdir -p ~/Applications ~/.local/share/applications'; ctl_x 1000x700
bg 'cd ~; APPIMAGE_EXTRACT_AND_RUN=1 exec /pkg/appimaged -v > /tmp/appimaged.log 2>&1'; sleep 12; c "cp /pkg/$v.AppImage ~/Applications/rustdesk-$v-x86_64.AppImage; chmod +x ~/Applications/*"; sleep 30
c 'grep -avE "fsnotify|otification" /tmp/appimaged.log | tail -7 | cut -c1-200; echo "-- the menu entry"; grep -hE "^(Icon|Name|Exec)=" ~/.local/share/applications/appimagekit*.desktop | head -3; echo "-- icon files"; find ~/.local/share/icons ~/.cache/thumbnails -type f -exec file {} \;'; docker cp ctl:/home/u/.cache/thumbnails/normal $O/icon-$v >/dev/null 2>&1; done; for f in $O/icon-*/*.png; do echo "$f opaque pixels: $(convert $f -alpha extract -format '%[fx:mean*w*h]' info:)"; done
