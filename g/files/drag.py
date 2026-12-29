"""drag.py <x> <y>: drags from there and says whether the X server answers and frames arrive."""
import sys, time, subprocess, os
import rd, message_pb2 as pb
x, y = map(int, sys.argv[1:3]); SSH = os.environ['VMSSH'].split()
def geom():
    try: return subprocess.run(SSH + ["DISPLAY=:0 XAUTHORITY=$(ls /home/alice/.Xauthority /tmp/serverauth.* 2>/dev/null | head -1) timeout 4 xwininfo -name victim | awk '/Absolute|Width|Height/{printf \"%s \", $NF}'; [ ${PIPESTATUS[0]} = 124 ] && echo X SERVER BLOCKED"], capture_output=True, text=True, timeout=20, stdin=subprocess.DEVNULL).stdout.strip()
    except subprocess.TimeoutExpired: return 'X SERVER BLOCKED'
def m(mask, x, y): c.send(pb.Message(mouse_event=pb.MouseEvent(mask=mask, x=x, y=y))); c.hold(0.15)
c = rd.Conn(); c.log_in(); c.hold(3); print('before       ', geom())
m(0, x, y); m(0, x + 1, y); m(9, x + 1, y); c.hold(0.5)
for i in range(1, 9): m(0, x + i * 20, y + i * 15)
f = c.frames; c.hold(3); print('frames in 3 s with the button held:', c.frames - f)
m(10, x + 160, y + 120); c.hold(1); print('after release', geom()); f = c.frames; c.hold(5); print('frames in the next 5 s:', c.frames - f)
c.close()
