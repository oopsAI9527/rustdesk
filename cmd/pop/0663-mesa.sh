vm 'cp /root/st.log /root/st2.log 2>/dev/null; python3 - <<P
L=open("/root/st.log",errors="replace").read().split("\n")
mine=[(n,l) for n,l in enumerate(L) if l.startswith("19091 ")]
i=next(k for k,(n,l) in enumerate(mine) if "02:33:26.349" in l and "card0" in l)
for n,l in mine[max(0,i-60):i+25]: print(n,l[:170])
P
ls -l /dev/dri; ls /usr/share/glvnd/egl_vendor.d'
