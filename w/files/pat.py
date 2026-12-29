#!/usr/bin/env python3
# pat.py [monitor index] [fps] : fullscreen test picture that logs pointer and key events to stdout.
import sys, time, os
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, Gdk, GLib
mon = int(sys.argv[1]) if len(sys.argv) > 1 else 0
fps = float(sys.argv[2]) if len(sys.argv) > 2 else 10
BARS = [(255,255,255),(255,255,0),(0,255,255),(0,255,0),(255,0,255),(255,0,0),(0,0,255),(128,128,128)]
n = 0
def log(*a): print('%.2f' % time.time(), *a, flush=True)
def draw(w, cr):
    a = w.get_allocation(); W, H = a.width, a.height
    for i, (r, g, b) in enumerate(BARS):
        cr.set_source_rgb(r/255, g/255, b/255); cr.rectangle(int(W*i/8), 0, W//8+1, H); cr.fill()
    # counter: 16 cells across the middle, white = 1
    for i in range(16):
        v = 1 if (n >> (15-i)) & 1 else 0
        cr.set_source_rgb(v, v, v); cr.rectangle(int(W*i/16), int(H*0.45), W//16+1, int(H*0.1)); cr.fill()
    s = 100
    for (x, y, c) in ((0,0,(1,0,0)),(W-s,0,(0,1,0)),(0,H-s,(0,0,1)),(W-s,H-s,(1,1,1))):
        cr.set_source_rgb(0,0,0); cr.rectangle(x-20 if x else 0, y-20 if y else 0, s+20, s+20); cr.fill()
        cr.set_source_rgb(*c); cr.rectangle(x, y, s, s); cr.fill()
    return False
win = Gtk.Window(); win.set_title('pat'); d = Gtk.DrawingArea(); win.add(d); d.connect('draw', draw)
win.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.KEY_PRESS_MASK | Gdk.EventMask.SCROLL_MASK)
win.connect('button-press-event', lambda w, e: log('BTN', e.button, round(e.x), round(e.y)))
last = [0]
def motion(w, e):
    if time.time() - last[0] > 0.05: last[0] = time.time(); log('MOVE', round(e.x), round(e.y))
win.connect('motion-notify-event', motion)
win.connect('key-press-event', lambda w, e: log('KEY', Gdk.keyval_name(e.keyval), e.hardware_keycode, repr(e.string)))
win.connect('configure-event', lambda w, e: log('SIZE', e.width, e.height))
win.connect('destroy', Gtk.main_quit)
def tick():
    global n
    # one second of motion, one second still: the flicker of #11192 is seen when motion stops
    if int(time.time()) % 2 == 0: n = (n + 1) & 0xffff; d.queue_draw()
    return True
GLib.timeout_add(int(1000/fps), tick)
disp = Gdk.Display.get_default(); scr = disp.get_default_screen()
log('BACKEND', type(disp).__name__, 'monitors', [(m.get_geometry().x, m.get_geometry().y, m.get_geometry().width, m.get_geometry().height, m.get_scale_factor()) for m in (disp.get_monitor(i) for i in range(disp.get_n_monitors()))])
win.show_all(); win.fullscreen_on_monitor(scr, mon); win.present()
Gtk.main()
