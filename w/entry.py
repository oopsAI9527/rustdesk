#!/usr/bin/env python3
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk
w = Gtk.Window(); e = Gtk.Entry(); w.add(e); e.connect('changed', lambda x: print('TEXT', x.get_text(), flush=True))
w.connect('destroy', Gtk.main_quit); w.show_all(); w.fullscreen(); e.grab_focus(); w.present(); Gtk.main()
