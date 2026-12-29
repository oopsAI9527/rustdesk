#!/usr/bin/env python3
# absclick.py x y [x y ...] on a 1920x1080 screen (root): clicks like a tablet
import sys, time
from evdev import UInput, AbsInfo, ecodes as e
u = UInput({e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT], e.EV_ABS: [(e.ABS_X, AbsInfo(0, 0, 1919, 0, 0, 0)), (e.ABS_Y, AbsInfo(0, 0, 1079, 0, 0, 0))]}, name='e2e-abs')
time.sleep(1.2); a = [int(v) for v in sys.argv[1:]]
for x, y in zip(a[::2], a[1::2]):
    u.write(e.EV_ABS, e.ABS_X, x); u.write(e.EV_ABS, e.ABS_Y, y); u.syn(); time.sleep(0.3)
    u.write(e.EV_KEY, e.BTN_LEFT, 1); u.syn(); time.sleep(0.08); u.write(e.EV_KEY, e.BTN_LEFT, 0); u.syn(); time.sleep(0.6)
