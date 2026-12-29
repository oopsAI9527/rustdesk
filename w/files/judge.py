#!/usr/bin/env python3
# judge.py <controller output> <clicks log> <layout>: per click, which monitor and point it should hit and which it hit
import re, sys
lay = {l.split()[1]: list(map(float, l.split()[2:7])) for l in open(sys.argv[3]) if l.startswith('OUT')}
btn = sorted({(float(t), l, float(x), float(y)) for t, l, x, y in re.findall(r'^([\d.]+) BTN (\d) ([-\d.]+) ([-\d.]+)', open(sys.argv[2]).read(), re.M)})
shows = {}; ok = bad = 0
for l in open(sys.argv[1]):
    m = re.match(r'SHOW (both )?display (\d+).*shows (\S+)', l)
    if m:
        if m[3] != 'nothing' or m[2] not in shows: shows[m[2]] = m[3]
        print('  ' + l.strip())
    m = re.match(r'SENT ([\d.]+) (\w+) display (\d) frac ([\d.]+) ([\d.]+) xy (-?\d+) (-?\d+) \| (.*)', l)
    if not m: continue
    t, tag, i, fx, fy = float(m[1]), m[2], m[3], float(m[4]), float(m[5]); v = shows.get(i, '?')[-1]
    hit = next((b for b in btn if -0.4 < b[0] - t < 0.6), None)
    if v not in lay: print('  %s display %s: picture unknown, hit %s' % (tag, i, hit and hit[1:])); bad += 1; continue
    x, y, w, h, sc = lay[v]; ex, ey = fx * (int(w / sc) - 1), fy * (int(h / sc) - 1)
    r = 'NOTHING HIT' if hit is None else 'hit V%s %.0f,%.0f' % hit[1:]
    good = hit is not None and hit[1] == v and abs(hit[2] - ex) <= 2 and abs(hit[3] - ey) <= 2; ok += good; bad += not good
    print('  %s %s display %s sent %s,%s want V%s %.0f,%.0f %s | %s' % ('ok ' if good else 'BAD', tag, i, m[6], m[7], v, ex, ey, r, m[8]))
print('RESULT good %d bad %d' % (ok, bad))
