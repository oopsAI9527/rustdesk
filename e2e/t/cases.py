import os, subprocess, sys, tempfile, threading, time
import psutil
from term import *

WIN = os.name == 'nt'
ENTER = '\r' if WIN else '\n'
PROG = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'prog.py')
RUN = (f"& '{sys.executable}' '{PROG}' " if WIN else f"python3 '{PROG}' ")
START = 6 if WIN else 0.7     # until the shell shows its prompt


def server():
    best = None
    for p in psutil.process_iter(['cmdline', 'pid']):
        if '--server' in (p.info['cmdline'] or []): best = p
    return best


def shells():
    """What the terminals have started and is still running."""
    out = []
    for p in psutil.process_iter(['cmdline', 'pid', 'name']):
        c = ' '.join(p.info['cmdline'] or [])
        if 'prog.py' in c or '--terminal-helper' in c: out.append(p.info['name'] + (' prog.py' if 'prog.py' in c else ''))
    s = server()
    if s and not WIN: out += [p.name() for p in s.children(recursive=True) if p.name() in ('bash', 'sh')]
    return out


def ready(t, tid=1):
    """Waits for the prompt."""
    t.until(lambda: ('PS ' in t.text(tid) if WIN else '$' in t.text(tid)), 30); t.hold(0.5)


def loss(rounds, n=20000, w=90, rate=None, rcvbuf=None, label='fast client', code=3, tail=''):
    bad = lost = 0; codes = {}; took = []; peak = 0
    for i in range(rounds):
        t = Term(rate=rate, rcvbuf=rcvbuf); t.open(); ready(t); t0 = time.time()
        t.type(RUN + f'flood {n} {w}; {tail}exit {code}' + ENTER)
        s = server(); base = s.memory_info().rss; stop = threading.Event(); top = [0]
        def watch():
            while not stop.wait(0.05): top[0] = max(top[0], s.memory_info().rss - base)
        threading.Thread(target=watch, daemon=True).start()
        done = 'closed'
        try:
            while 1 not in t.closed:
                if not t.until(lambda: 1 in t.closed, 5) and time.time() - max(t.last_data, t0) > 20: done = 'no closed, silent for 20 s'; break
        except EOFError as e: done = f'connection ended: {e}'
        stop.set(); took.append(round(max(t.last_data, t0) - t0, 1)); peak = max(peak, top[0])
        m = lines(t.text(), n); bad += m > 0; lost += m
        k = str(t.closed[1]) if 1 in t.closed else done; codes[k] = codes.get(k, 0) + 1
        t.leave(); time.sleep(GAP)
    print(f'loss, {label}: {n} lines of {w} x {rounds} | terminals with lost lines {bad}/{rounds}, lines lost {lost} | exit codes {codes} | seconds {took} | server memory +{peak >> 20} MiB', flush=True)


GAP = 8 if WIN else 0.3     # longer than the connection manager takes to go away (#17871)


def reconnect(rounds, how='vanish'):
    silent = total = 0; detail = []
    for i in range(rounds):
        a = Term(persistent=True); sid = a.open(1).service_id
        for k in (2, 3, 4): a.open(k)
        for k in (1, 2, 3, 4): ready(a, k)
        for k in (1, 2, 3, 4): a.type(RUN + 'clock' + ENTER, k)
        a.hold(3); getattr(a, how)(); time.sleep(1)
        b = Term(service=sid, persistent=True)
        for k in (1, 2, 3, 4): b.open(k)
        b.hold(1)
        for k in (1, 2, 3, 4): b.type(b'\x03', k)
        b.hold(2)
        for k in (1, 2, 3, 4): b.type(RUN + 'slow' + ENTER, k)
        b.until(lambda: all('alldone' in b.text(k) for k in (1, 2, 3, 4)), 12)
        r = [lines(b.text(k), 20) for k in (1, 2, 3, 4)]
        silent += sum(1 for x in r if x); total += 4; detail.append(r)
        for k in (1, 2, 3, 4): b.action(close=pb.CloseTerminal(terminal_id=k))
        b.hold(0.5); b.leave(); time.sleep(GAP)
    print(f'reconnect after {how}: terminals with missing output {silent}/{total}, lines missing of 20 per terminal {detail}', flush=True)


def wedge(how, small=False):
    time.sleep(GAP); before = len(shells())
    t = Term(); t.open(); ready(t); t.type(RUN + 'yes' + ENTER); t.hold(3)
    try:
        if small:
            for i in range(2000): t.type('y' * 19 + ENTER)
        else:
            t.type(('y' * 79 + ENTER) * 500)
        t.hold(1)
    except (OSError, EOFError) as e: print('   while pasting:', repr(e))
    getattr(t, how)(); t0 = time.time(); r = None; last = ''
    while time.time() - t0 < 100:
        u = None
        try:
            u = Term(); u.sock.settimeout(5); u.open(wait=8); u.type("echo wo''rks" + ENTER)
            if u.until(lambda: 'works' in u.text(), 15 if WIN else 5): r = round(time.time() - t0, 1); u.leave(); break
            last = 'opened, no output'
        except (RuntimeError, OSError, EOFError, TimeoutError) as e: last = repr(e)
        if u: u.kill()
        time.sleep(1)
    time.sleep(2); left = None
    while time.time() - t0 < 160:
        left = shells()
        if len(left) <= before: break
        time.sleep(1)
    print(f'unread input ({"2000 small messages" if small else "one 40 KB paste"}), client {how}: a new terminal works after {str(r) + " s" if r is not None else "more than 100 s (" + last + ")"} | processes left {left} after {time.time() - t0:.0f} s', flush=True)
    return r is not None


def half(how):
    f = os.path.join(tempfile.gettempdir(), 'half-typed')
    try: os.remove(f)
    except FileNotFoundError: pass
    t = Term(); t.open(); ready(t); t.type(f"New-Item '{f}'" if WIN else f'touch {f}'); t.hold(1); getattr(t, how)(); time.sleep(GAP if how != 'vanish' else 45)
    print(f'command typed without Enter, client {how}: executed = {os.path.exists(f)}', flush=True)


def exits():
    for code in (0, 3, 255):
        t = Term(); t.open(); ready(t); t0 = time.time(); t.type(f'exit {code}' + ENTER)
        try: t.until(lambda: 1 in t.closed, 15)
        except EOFError as e: print('   ', e)
        print(f'exit {code}: ' + (f'closed with {t.closed[1]} after {t.times[1] - t0:.2f} s' if 1 in t.closed else 'no closed within 15 s'), flush=True); t.leave(); time.sleep(GAP)


def exit_codes(rounds, codes=(0, 1, 255, 259)):
    """The same exit codes again and again, in one connection."""
    t = Term(); bad = []; took = []; tid = 0
    for i in range(rounds):
        for code in codes if WIN else codes[:3]:
            tid += 1; t.open(tid); ready(t, tid); t0 = time.time(); t.type(f'exit {code}' + ENTER, tid); t.until(lambda: tid in t.closed, 20); took.append(round(time.time() - t0, 2))
            if t.closed.get(tid) != code: bad.append((code, t.closed.get(tid, 'never closed')))
    print(f'exit codes {codes} x {rounds}: wrong {len(bad)} of {tid} {bad[:6]}, closed after {min(took)} to {max(took)} s', flush=True); t.leave(); time.sleep(GAP)


def startup(rounds):
    """Seconds from the opening of a tab to its prompt."""
    t = Term(); took = []
    for tid in range(1, rounds + 1):
        t0 = time.time(); t.open(tid); t.until(lambda: ('PS ' if WIN else '$') in t.text(tid), 60); took.append(round(time.time() - t0, 2)); t.type('exit 0' + ENTER, tid); t.hold(1)
    print(f'startup: median {sorted(took)[rounds // 2]} s, {took}', flush=True); t.leave(); time.sleep(GAP)


def background():
    """The shell exits while a job in its terminal keeps printing."""
    t = Term(); t.open(); ready(t); t0 = time.time()
    t.type((f"Start-Process -NoNewWindow '{sys.executable}' -ArgumentList '{PROG}','yesfor','40'; Start-Sleep 2; exit 7" if WIN else RUN + 'yesfor 15 & sleep 0.3; exit 7') + ENTER); t.until(lambda: 1 in t.closed, 60)
    print(f'exit with a printing background job: closed with {t.closed.get(1, "nothing")} after {time.time() - t0:.2f} s', flush=True); t.leave(); time.sleep(3); print(f'   left {shells()}', flush=True); time.sleep(14)


def exec_sudo():
    """The shell is replaced by a printing program of another user, which cannot be killed. The tab is closed."""
    t = Term(); t.open(); ready(t); t.type(f"exec sudo -n python3 '{PROG}' yes" + ENTER); t.hold(4); got = len(t.text()); t.leave(); time.sleep(6)
    s = server(); a = s.cpu_times(); time.sleep(4); b = s.cpu_times(); cpu = (b.user + b.system - a.user - a.system) / 4
    out = subprocess.run(['pgrep', '-fl', 'prog.py'], capture_output=True, text=True).stdout.split('\n')
    print(f'exec sudo: {got} bytes read, 6 s after the close {len([x for x in out if x])} processes left, server uses {cpu:.0%} of a CPU', flush=True)
    subprocess.run(['sudo', '-n', 'pkill', '-f', 'prog.py'])


def takeover():
    """The first connection of a non-persistent terminal vanishes and ends while the second one uses it."""
    a = Term(); sid = a.open(1).service_id; ready(a); a.vanish(); time.sleep(1)
    b = Term(service=sid); b.open(1); b.hold(1); t0 = time.time(); end = None
    while time.time() - t0 < 150:
        b.hold(5)
        if 1 in b.closed: end = f'closed with {b.closed[1]}'; break
        mark = f'alive{int(time.time())}'; b.type(f"echo {mark[:3]}''{mark[3:]}" + ENTER)
        if not b.until(lambda: mark in b.text(), 5): end = b.end or 'no answer'; break
    print(f'non-persistent terminal reopened after a network cut: {"works for 150 s" if end is None else f"dead after {time.time() - t0:.0f} s ({end})"}', flush=True); b.leave(); time.sleep(GAP)


def idle(minutes=67):
    t = Term(); t.open(); ready(t); t0 = time.time(); end = None
    while time.time() - t0 < minutes * 60 and end is None:
        try: t.hold(10)
        except EOFError as e: end = repr(e)
        if 1 in t.closed: end = f'closed with {t.closed[1]}'
        if end is None and not shells(): end = 'the shell is gone, nothing told to the client'
    print(f'connected, nothing typed: {"shell alive after" if end is None else end + " after"} {(time.time() - t0) / 60:.1f} min', flush=True); t.kill()


def flood_close():
    """A tab is closed while its program prints without end."""
    t = Term(); t.open(1); t.open(2); ready(t, 1); ready(t, 2); t.type(RUN + 'yes' + ENTER, 1); t.hold(4)
    t0 = time.time(); t.action(close=pb.CloseTerminal(terminal_id=1)); t.type("echo sti''ll" + ENTER, 2)
    try: ok = t.until(lambda: 'still' in t.text(2), 60)
    except EOFError as e: ok = False; print('   ', e)
    t1 = time.time() - t0; t.kill(); time.sleep(GAP); u = None
    try: u = Term(); u.open(); ready(u); new = 'works'; u.leave()
    except Exception as e: new = repr(e)
    time.sleep(GAP); print(f'tab closed while it prints: the other tab {f"answers after {t1:.2f} s" if ok else "is dead for 60 s"}, a new connection {new} | processes left {shells()}', flush=True)


def detached():
    """The program closes the terminal, and exits later."""
    if WIN: return
    t = Term(); t.open(); ready(t); t0 = time.time(); t.type("exec sh -c 'sleep 2; exit 3' < /dev/null > /dev/null 2>&1" + ENTER); t.until(lambda: 1 in t.closed, 15)
    print(f'terminal closed 2 s before the exit: closed with {t.closed.get(1)} after {time.time() - t0:.2f} s', flush=True); t.leave(); time.sleep(GAP)


def reopen():
    """The network is cut, the client reconnects, closes its window and opens the terminal again."""
    a = Term(); sid = a.open(1).service_id; ready(a); a.vanish(); time.sleep(1)
    b = Term(service=sid); b.open(1); b.hold(1); b.leave(); time.sleep(2)
    c = Term(service=sid); c.open(1); ready(c); c.type(RUN + 'slow' + ENTER); c.until(lambda: 'alldone' in c.text(), 15); miss = lines(c.text(), 20); t0 = time.time(); end = None
    while time.time() - t0 < 150 and end is None:
        c.hold(5)
        if 1 in c.closed: end = f'closed with {c.closed[1]}'; break
        mark = f'alive{int(time.time())}'; c.type(f"echo {mark[:3]}''{mark[3:]}" + ENTER)
        if not c.until(lambda: mark in c.text(), 5): end = c.end or 'no answer'
    print(f'opened again after a cut and a reconnect: {miss} of 20 lines missing, {"works for 150 s" if end is None else f"dead after {time.time() - t0:.0f} s ({end})"}', flush=True); c.leave(); time.sleep(GAP)


def ctrlc():
    """Ctrl+C in quiet and printing programs, with what the terminal shows afterwards."""
    for name, cmd in (('sleep', f'{RUN}sleep30'), ('ping', 'ping -t 127.0.0.1'), ('clock', RUN + 'clock'), ('yesfor 40', RUN + 'yesfor 40'), ('Start-Sleep', 'Start-Sleep 30')):
        t = Term(); t.open(); ready(t); t.type(cmd + ENTER); t.hold(5); t0 = time.time(); t.type(b'\x03'); t.hold(1); t.type("echo sto''pped" + ENTER)
        try: ok = t.until(lambda: b'stopped' in t.out[1][-4000:], 60)
        except EOFError as e: ok = False; print('   ', e)
        print(f'Ctrl+C in {name}: {"%.2f s" % (time.time() - t0) if ok else "no answer in 60 s"} | tail {t.out[1][-90:]!r}', flush=True); t.kill(); time.sleep(GAP)


def reopen_tty():
    """The shell gives up its terminal completely and opens it again a second later."""
    t = Term(); t.open(); ready(t); t.type("exec sh -c 'sleep 1; exec sh -i </dev/tty >/dev/tty 2>&1' </dev/null >/dev/null 2>&1" + ENTER); t.hold(3); t.type("echo wo''rks" + ENTER)
    ok = t.until(lambda: 'works' in t.text()[-200:], 10); t.type('exit 3' + ENTER); t.until(lambda: 1 in t.closed, 10)
    print(f'terminal given up and opened again: {"works" if ok else "SILENT"}, exit {t.closed.get(1, "never closed")}', flush=True); t.leave(); time.sleep(GAP)


def interrupt(rate=None, prog='yes', limit=60):
    t = Term(rate=rate, rcvbuf=8192 if rate else None); t.open(); ready(t); t.type(RUN + prog + ENTER); s = server(); t.hold(8); rss = s.memory_info().rss
    t0 = time.time(); t.type(b'\x03'); WIN and t.hold(1); t.type("echo sto''pped" + ENTER)  # Windows drops input that is waiting when Ctrl+C comes
    try: ok = t.until(lambda: b'stopped' in t.out[1][-4000:], limit)
    except EOFError as e: ok = False; print('   ', e)
    print(f'Ctrl+C while {prog} prints{f", client reads {rate >> 10} KiB/s" if rate else ""}: {"%.2f s" % (time.time() - t0) if ok else f"no answer in {limit} s"} | server memory {rss >> 20} MiB', flush=True); t.kill(); time.sleep(GAP)


if __name__ == '__main__':
    for call in sys.argv[1:]:
        try: eval(call)
        except Exception as e: print(call, '->', repr(e), flush=True)
