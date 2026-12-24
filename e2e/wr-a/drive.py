#!/usr/bin/env python3
# drive.py SECRET WORK OUT: file transfers from this machine (controller) to hosts elsewhere, over WebRTC only.
# Prints no address, ID or password. Results: OUT/results.jsonl, logs under OUT/logs (sealed by the caller).
import glob, hashlib, json, os, shutil, signal, subprocess, sys, time
SECRET, W, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
L = [l.strip() for l in open(SECRET) if l.strip()]
IP, KEY, PW, ID_REL, ID_WIN, ID_CNT, TOK = L[0], L[1], L[2], L[3], L[4], L[5], L[6]
MB = int(os.environ.get('MB', '64')); ROUNDS = int(os.environ.get('ROUNDS', '3'))
SHA = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'f%d.sha256' % MB)).read().split()[0]
HOME = W + '/home'; CFG = HOME + '/.config/rustdesk'; LOGD = HOME + '/.local/share/logs/RustDesk'
DBG = 'debug,reqwest=warn,hyper_util=warn,rustls=warn,webrtc=warn,webrtc_dtls=debug'
os.makedirs(CFG + '/peers', exist_ok=True); os.makedirs(W + '/recv', exist_ok=True); os.makedirs(OUT + '/logs', exist_ok=True)
open(CFG + '/RustDesk2.toml', 'w').write(
    "rendezvous_server = ''\nnat_type = 0\nserial = 0\n\n[options]\ncustom-rendezvous-server = '%s:43116'\nrelay-server = '%s:43117'\n"
    "key = '%s'\nenable-lan-discovery = 'N'\nenable-check-update = 'N'\n" % (IP, IP, KEY))
open(CFG + '/RustDesk_local.toml', 'w').write(
    "[options]\nenable-webrtc = 'Y'\nenable-udp-punch = 'N'\nenable-ipv6-punch = 'N'\nenable-tcp-punch = 'N'\n")
# XDG_CONFIG_HOME outranks HOME where it is set, so name both: the client must read the config written above.
ENV = dict(os.environ, HOME=HOME, XDG_CONFIG_HOME=HOME + '/.config', XDG_DATA_HOME=HOME + '/.local/share', DISPLAY=os.environ.get('XDISP', ':99'), LIBGL_ALWAYS_SOFTWARE='1')
DEV = os.environ.get('DEV') or subprocess.run("ip -4 route get 1.1.1.1 | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p'", shell=True, capture_output=True, text=True).stdout.strip()
def tx(): return int(open('/sys/class/net/%s/statistics/tx_bytes' % DEV).read())
def sh(c): return subprocess.run(c, shell=True, env=ENV, capture_output=True, text=True).stdout
def stop():
    sh('for w in $(xdotool search --onlyvisible --class rustdesk 2>/dev/null); do wmctrl -i -c $w 2>/dev/null; done')
    time.sleep(1.5); sh('pkill -x rustdesk'); time.sleep(1); sh('pkill -9 -x rustdesk'); time.sleep(0.5)
def transfer(tag, app, hid, direction, extra_env):
    stop(); shutil.rmtree(LOGD, ignore_errors=True)
    dst = '%s/recv/%s.bin' % (W, tag)
    for f in (dst, dst + '.download'):
        if os.path.exists(f): os.remove(f)
    if direction == 'down':
        key, job = 'write_jobs', dict(id=1, remote='/work/data/f%d.bin' % MB, to=dst, show_hidden=False, file_num=0, is_remote=True, auto_start=True)
    else:
        key, job = 'read_jobs', dict(id=1, remote='/home/ubuntu/recv/%s.bin' % tag, to='%s/data/f%d.bin' % (W, MB), show_hidden=False, file_num=0, is_remote=False, auto_start=True)
    open('%s/peers/%s.toml' % (CFG, hid), 'w').write(
        "[info]\nusername = 'ubuntu'\nhostname = 'host'\nplatform = 'Linux'\n\n[transfer]\n%s = ['%s']\n" % (key, json.dumps(job, separators=(',', ':'))))
    out = open('%s/logs/%s.stdout.log' % (OUT, tag), 'w')
    env = dict(ENV); env.update(extra_env)
    tx0 = tx(); start = time.time(); first = done = idle = None; win = [(start, tx0)]; peak = 0; ok = False
    p = subprocess.Popen(['%s/app-%s/usr/share/rustdesk/rustdesk' % (W, app), '--file-transfer', hid, '--password', PW], env=env, stdout=out, stderr=subprocess.STDOUT, cwd=HOME)
    size = MB << 20
    while time.time() - start < 150:
        now = time.time()
        if direction == 'down':
            if first is None and (os.path.exists(dst + '.download') or os.path.exists(dst)): first = now
            if os.path.exists(dst): done = now; ok = True; break
        else:
            # The far end has the file; here the end shows as the send rate falling away after at least its size went out.
            t = tx(); win.append((now, t))
            while win[0][0] < now - 1.0: win.pop(0)
            rate = t - win[0][1]; peak = max(peak, rate)
            if first is None and t - tx0 > 300000: first = now
            if first is not None and t - tx0 >= size and rate < max(peak * 0.05, 60000):
                if idle is None: idle = now
                if now - idle > 2.5: done = idle - 1.0; ok = True; break
            else: idle = None
        time.sleep(0.02)
    time.sleep(1.0); stop(); out.close()
    r = dict(tag=tag, app=app, dir=direction, mb=MB, env=' '.join('%s=%s' % (k, 'on' if k == 'RUST_LOG' else v) for k, v in extra_env.items()),
             done=ok, t_first=first, t_done=done, load=open('/proc/loadavg').read().split()[0], tx_mb=round((tx() - tx0) / 1048576, 1))
    if ok: r['secs'] = round(done - first, 2); r['mbps'] = round(MB * 1.048576 / max(done - first, 0.01), 2)
    if direction == 'down' and ok:
        h = hashlib.sha256()
        with open(dst, 'rb') as f:
            for b in iter(lambda: f.read(1 << 20), b''): h.update(b)
        r['sha_ok'] = h.hexdigest() == SHA
    for f in (dst, dst + '.download'):
        if os.path.exists(f): os.remove(f)
    logs = glob.glob(LOGD + '/**/*.log', recursive=True) + ['%s/logs/%s.stdout.log' % (OUT, tag)]
    text = ''.join(open(f, errors='replace').read() for f in logs)
    tr = [l.split('establish ')[1].split(' ')[0] for l in text.splitlines() if 'used to establish ' in l]
    r['transport'] = tr[-1] if tr else 'none'
    r['discards_here'] = text.count('discarded duplicated packet')
    r['window_line'] = text.count('SCRATCH dtls replay window')
    if os.path.isdir(LOGD): shutil.move(LOGD, '%s/logs/%s.d' % (OUT, tag))
    open(OUT + '/results.jsonl', 'a').write(json.dumps(r) + '\n')
    print(json.dumps({k: v for k, v in r.items() if k not in ('t_first', 't_done')}), flush=True)
    return r
def probe(label):
    for rate in (2000, 8000, 16000):
        o = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'uprobe.py'), IP, '43114', TOK, '20000', '1100', str(rate)],
                           capture_output=True, text=True).stdout.strip()
        open(OUT + '/probe.jsonl', 'a').write(json.dumps(dict(label=label, t=time.time(), r=o)) + '\n')
        print('probe', label, o, flush=True)
W8 = {'RD_REPLAY_WINDOW': '8192'}
if os.environ.get('PLAN') == 'test':
    transfer('t-u-rel', 'r155', ID_REL, 'up', {})
    transfer('t-c-d', 'r155', ID_REL, 'down', {'RUST_LOG': DBG})
    probe('test')
    sys.exit(0)
if os.environ.get('PLAN') == 'c1024':
    # counting only: the receiver's window at 64 and at 1024, both directions (the hosts log their own side)
    W1 = {'RD_REPLAY_WINDOW': '1024', 'RUST_LOG': DBG}
    probe('start')
    for i in (1, 2):
        r = transfer('c-d-w64-%d' % i, 'w', ID_REL, 'down', {'RUST_LOG': DBG})
        if i == 1 and not r['done']: sys.exit('the first transfer did not finish')
        transfer('c-d-w1024-%d' % i, 'w', ID_REL, 'down', W1)
        transfer('c-u-w1024-%d' % i, 'r155', ID_WIN, 'up', {})
        transfer('c-u-r155-%d' % i, 'r155', ID_CNT, 'up', {})
    probe('end')
    sys.exit(0)
probe('start')
for i in range(1, ROUNDS + 1):
    r = transfer('d-r155-%d' % i, 'r155', ID_REL, 'down', {})
    if i == 1 and not r['done']: sys.exit('the first transfer did not finish')
    transfer('d-w8192-%d' % i, 'w', ID_REL, 'down', W8)
    transfer('d-w64-%d' % i, 'w', ID_REL, 'down', {})
    transfer('u-rel-%d' % i, 'r155', ID_REL, 'up', {})
    transfer('u-win-%d' % i, 'r155', ID_WIN, 'up', {})
probe('middle')
transfer('c-d-r155', 'r155', ID_REL, 'down', {'RUST_LOG': DBG})
transfer('c-d-w64', 'w', ID_REL, 'down', {'RUST_LOG': DBG})
transfer('c-d-w8192', 'w', ID_REL, 'down', dict(W8, RUST_LOG=DBG))
transfer('c-u-cnt-1', 'r155', ID_CNT, 'up', {})
transfer('c-u-cnt-2', 'r155', ID_CNT, 'up', {})
probe('end')
