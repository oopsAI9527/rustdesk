#!/usr/bin/env python3
# share.py [name] : if a portal screen picker is open, select a screen (the first, or one named so) and press Share. dump: print the tree.
import sys, time, gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
want = sys.argv[1] if len(sys.argv) > 1 else 'Virtual-1'
def walk(a, d=0, acc=None):
    acc = [] if acc is None else acc
    try:
        acc.append((a, d, a.get_role_name(), a.get_name() or ''))
        for i in range(a.get_child_count()):
            c = a.get_child_at_index(i)
            if c is not None: walk(c, d + 1, acc)
    except Exception as ex: pass
    return acc
def nodes():
    desk = Atspi.get_desktop(0); out = []
    for i in range(desk.get_child_count()):
        app = desk.get_child_at_index(i)
        if app is not None and 'portal' in (app.get_name() or '').lower(): out += walk(app)
    return out
def has(a, s): return a.get_state_set().contains(s)
S = Atspi.StateType
ns = nodes()
if want == 'dump':
    for a, d, r, n in ns: print('  ' * d + r, repr(n), 'checked' if has(a, S.CHECKED) else '', '' if has(a, S.SENSITIVE) else 'off')
    sys.exit()
virt = want == '--virtual'; every = want == '--all'
isbtn = lambda r: r in ('button', 'push button')
def share(ns): return next((a for a, d, r, n in ns if isbtn(r) and n.replace('&', '') in ('Share', 'Allow')), None)
b = share(ns)
if b is None:
    # a request for one screen: the card itself shares
    key = 'virtual screen' if virt else want.lower()
    c = [x for x in ns if key in x[3].lower() and x[2] in ('check box', 'button', 'push button', 'list item', 'toggle button', 'radio button')]
    c.sort(key=lambda x: x[2] not in ('button', 'push button'))
    for a, d, r, n in c:
        try: print('card', r, repr(n)); print('press', a.get_action_iface().do_action(0)); sys.exit()
        except AttributeError as ex: print('no action', ex)
    print('no picker'); sys.exit(1)
if not has(b, S.SENSITIVE):
    skip = ('region', 'without asking', 'remember', 'allow remote', 'virtual screen', 'workspace')
    c = [x for x in ns if x[2] in ('check box', 'toggle button', 'list item', 'table cell') and not any(k in x[3].lower() for k in skip)]
    if virt: c = [x for x in ns if x[2] in ('check box', 'toggle button', 'list item') and 'virtual' in x[3].lower() and 'new' in x[3].lower() + ' new' and 'Virtual-' not in x[3]]
    c.sort(key=lambda x: want not in x[3])
    if every: c = [x for x in c if 'Virtual-' in x[3] and x[2] in ('check box', 'toggle button')]
    print('candidates', [(r, n) for _, _, r, n in c][:6])
    for a, d, r, n in c:
        try: ok = a.get_action_iface().do_action(0)
        except Exception as ex: ok = str(ex)
        time.sleep(0.5); b = share(nodes())
        print('toggle', r, repr(n), ok)
        if not every and b is not None and has(b, S.SENSITIVE): break
b = share(nodes())
if b is not None and has(b, S.SENSITIVE): print('press', b.get_action_iface().do_action(0))
else: print('Share stays disabled'); sys.exit(1)
