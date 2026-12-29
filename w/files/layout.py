#!/usr/bin/env python3
# layout.py "1920x1080 0,0 1 p" "2560x1440 1920,0 1.5" : modes, logical positions, scales of Virtual-1, Virtual-2; p = primary. Prints what KDE made of it.
import json, subprocess, sys, time
k = lambda *a: subprocess.run(['timeout', '15', 'kscreen-doctor', *a], capture_output=True, text=True).stdout
def outs(): return {o['name']: o for o in json.loads(k('-j'))['outputs']}
def mode(o, wh):
    w, h = map(int, wh.split('x')); m = [m for m in o['modes'] if (m['size']['width'], m['size']['height']) == (w, h)]
    if not m: sys.exit('no mode %s, has %s' % (wh, sorted({(m['size']['width'], m['size']['height']) for m in o['modes']})))
    return sorted(m, key=lambda m: -m['refreshRate'])[0]['id']
if len(sys.argv) > 1:
    o = outs(); spec = [a.split() for a in sys.argv[1:]]
    args = []
    for i, s in enumerate(spec):
        n = 'Virtual-%d' % (i + 1); args += ['output.%s.enable' % n, 'output.%s.mode.%s' % (n, mode(o[n], s[0])), 'output.%s.scale.%s' % (n, s[2])]
    k(*args); time.sleep(3)
    k(*['output.Virtual-%d.position.%s' % (i + 1, s[1]) for i, s in enumerate(spec)], *['output.Virtual-%d.priority.%d' % (i + 1, 1 if 'p' in s[3:] else 2) for i, s in enumerate(spec)]); time.sleep(3)
for n, o in sorted(outs().items()):
    m = next((m['size'] for m in o['modes'] if m['id'] == o['currentModeId']), {})
    print('OUT', n[-1], o['pos']['x'], o['pos']['y'], m.get('width'), m.get('height'), o['scale'], 'priority', o.get('priority'), 'enabled', o['enabled'])
