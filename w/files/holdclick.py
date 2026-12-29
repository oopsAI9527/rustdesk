#!/usr/bin/env python3
# holdclick.py x y seconds: like absclick.py, with a few small moves first, and the device stays for that many seconds
import sys, time
from evdev import UInput, AbsInfo, ecodes as e
W, H = map(int, sys.argv[4:6]) if len(sys.argv) > 5 else (3840, 1440)
u = UInput({e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT], e.EV_ABS: [(e.ABS_X, AbsInfo(0, 0, W - 1, 0, 0, 0)), (e.ABS_Y, AbsInfo(0, 0, H - 1, 0, 0, 0))]}, name='e2e-hold')
time.sleep(1.5); x, y, s = map(int, sys.argv[1:4])
for d in (40, 20, 8, 3, 1, 0):
    u.write(e.EV_ABS, e.ABS_X, x - d); u.write(e.EV_ABS, e.ABS_Y, y - d); u.syn(); time.sleep(0.08)
time.sleep(0.5); u.write(e.EV_KEY, e.BTN_LEFT, 1); u.syn(); time.sleep(0.12); u.write(e.EV_KEY, e.BTN_LEFT, 0); u.syn(); time.sleep(s)
