# which open of a card node stayed master: follows opens, dups, closes and DROP_MASTER per descriptor in an strace log
import re, sys
pend = {}; fds = {}; out = []
for n, l in enumerate(open('/root/st.log', errors='replace')):
    m = re.match(r'(\d+) (\S+) (.*)', l)
    if not m: continue
    t, ts, s = m.groups()
    if s.endswith('<unfinished ...>'): pend[t] = s[:-len('<unfinished ...>')]; continue
    r = re.match(r'<\.\.\. \w+ resumed>(.*)', s)
    if r: s = pend.pop(t, '') + r.group(1)
    m = re.search(r'openat\(AT_FDCWD, "(/dev/dri/card\d+)".*= (\d+)$', s)
    if m: fds[int(m.group(2))] = [ts, t, n, 'open']; out.append((ts, t, n, 'open', m.group(2))); continue
    m = re.search(r'fcntl\((\d+), F_DUPFD_CLOEXEC, \d+\)\s*= (\d+)', s)
    if m and int(m.group(1)) in fds: fds[int(m.group(2))] = fds[int(m.group(1))][:3] + ['dup of ' + m.group(1)]; out.append((ts, t, n, 'dup ' + m.group(1), m.group(2))); continue
    m = re.search(r'ioctl\((\d+), .*MASTER.*\)\s*= (.*)', s) or re.search(r'ioctl\((\d+), _IOC\([^,]*, 0x64, 0x1[ef], 0\).*\)\s*= (.*)', s)
    if m: out.append((ts, t, n, 'DROP/SET_MASTER -> ' + m.group(2), m.group(1))); continue
    m = re.match(r'close\((\d+)\)\s*= 0', s)
    if m and int(m.group(1)) in fds: out.append((ts, t, n, 'close', m.group(1))); del fds[int(m.group(1))]
lo, hi = sys.argv[1], sys.argv[2]
for o in out:
    if lo <= o[0] <= hi: print(*o)
print('still open at the end:', fds)
