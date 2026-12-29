#!/usr/bin/env python3
# pat2.py LABEL X Y : still full-screen picture on the monitor whose logical origin is X,Y; logs clicks with their position in that window
import os, sys, time, gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, Gdk
lab, X, Y = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
MARK = {'1': (1, .5, 0), '2': (.5, 0, 1)}[lab]
box = .5
def log(*a): print('%.2f' % time.time(), *a, flush=True)
def draw(w, cr):
    a = w.get_allocation(); W, H = a.width, a.height
    cr.set_source_rgb(.85, .85, .85); cr.paint(); cr.set_source_rgb(.6, .6, .6)
    for i in range(0, W, 50): cr.rectangle(i, 0, 1, H)
    for i in range(0, H, 50): cr.rectangle(0, i, W, 1)
    cr.fill(); cr.set_source_rgb(*MARK); cr.rectangle(W * .3, H * .3, W * .1, H * .1); cr.fill()
    if os.environ.get('TOGGLE'): cr.set_source_rgb(0, .6, 0); cr.rectangle(W * box, H * .1, W * .05, H * .05); cr.fill()
disp = Gdk.Display.get_default(); scr = disp.get_default_screen(); n = None
for i in range(disp.get_n_monitors()):
    g = disp.get_monitor(i).get_geometry(); log('MON', i, g.x, g.y, g.width, g.height, disp.get_monitor(i).get_scale_factor())
    if (g.x, g.y) == (X, Y): n = i
if n is None: log('no monitor at', X, Y); sys.exit(1)
win = Gtk.Window(); win.set_title('pat2-' + lab); d = Gtk.DrawingArea(); win.add(d); d.connect('draw', draw)
win.add_events(Gdk.EventMask.BUTTON_PRESS_MASK)
def btn(w, e):
    log('BTN', lab, '%.1f' % e.x, '%.1f' % e.y)
    if os.environ.get('TOGGLE'): global box; box = .55 if box == .5 else .5; d.queue_draw()
win.connect('button-press-event', btn)
win.connect('configure-event', lambda w, e: log('SIZE', e.width, e.height))
win.connect('destroy', Gtk.main_quit); win.show_all(); win.fullscreen_on_monitor(scr, n); win.present(); Gtk.main()
