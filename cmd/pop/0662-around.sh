vm 'python3 - <<P
import re
L=open("/root/st.log",errors="replace").read().split("\n")
# lines around each card open whose descriptor is not followed by a DROP_MASTER of the same thread within 15 lines of that thread
by={}
for n,l in enumerate(L):
    t=l.split(" ",1)[0]; by.setdefault(t,[]).append(n)
pos={n:(t,i) for t,v in by.items() for i,n in enumerate(v)}
c=0
for n,l in enumerate(L):
    if "/dev/dri/card" in l and "openat" in l and "02:33:26" <= l.split(" ")[1] <= "02:33:32":
        t,i=pos[n]; nxt=[L[k] for k in by[t][i:i+4]]
        if not any("0x1f" in x or "MASTER" in x for x in nxt[1:]):
            c+=1
            if c<=4:
                print("=======",n)
                for k in by[t][max(0,i-14):i+8]: print(L[k][:170])
P'
