#!/usr/bin/env python3
"""dual.py <name> <steps> : controller for hosts with several displays. Steps: login wait=N | each | both | close
each: for every display the host offers, show it alone (as the app does) and click three points. both: show all, click the points of all.
The coordinates are those the app sends: display origin + fraction * (size / scale), flutter/lib/models/model.dart _getDisplaysRect."""
import hashlib, os, re, secrets, socket, sys, time
import av, numpy as np, message_pb2 as pb
T0 = time.time()
def log(*a): print('%6.1f' % (time.time() - T0), *a, flush=True)
def frame(data):
    n = len(data)
    for size, tag in ((0x3F, 0), (0x3FFF, 1), (0x3FFFFF, 2)):
        if n <= size: return ((n << 2) | tag).to_bytes(tag + 1, 'little') + data
    return ((n << 2) | 3).to_bytes(4, 'little') + data
class Conn:
    def __init__(s):
        s.sock = socket.create_connection(('127.0.0.1', 21118), timeout=10); s.buf = b''; s.dec = {}; s.pic = {}; s.n = {}; s.disp = []; s.cur = []
    def need(s, n, end):
        while len(s.buf) < n:
            left = end - time.time()
            if left <= 0: raise TimeoutError
            s.sock.settimeout(left); c = s.sock.recv(1 << 20)
            if not c: raise EOFError('peer closed')
            s.buf += c
    def recv(s, t):
        end = time.time() + t; s.need(1, end); h = (s.buf[0] & 3) + 1; s.need(h, end)
        n = int.from_bytes(s.buf[:h], 'little') >> 2; s.need(h + n, end)
        m = pb.Message(); m.ParseFromString(s.buf[h:h+n]); s.buf = s.buf[h+n:]; k = m.WhichOneof('union')
        if k == 'video_frame':
            v = m.video_frame; kind = v.WhichOneof('union'); d = v.display
            if d not in s.dec: s.dec[d] = av.CodecContext.create({'vp8s': 'vp8', 'vp9s': 'vp9'}[kind], 'r')
            for f in getattr(v, kind).frames:
                s.n[d] = s.n.get(d, 0) + 1
                try:
                    if f.key: s.dec[d] = av.CodecContext.create({'vp8s': 'vp8', 'vp9s': 'vp9'}[kind], 'r')
                    for p in s.dec[d].decode(av.Packet(f.data)): s.pic[d] = p
                except av.error.FFmpegError as e: log('decode', d, e)
        elif k == 'test_delay' and not m.test_delay.from_client: s.send(m)
        elif k == 'message_box': log('MSGBOX', m.message_box.title, '|', m.message_box.text)
        elif k == 'cursor_position': s.cur.append((m.cursor_position.x, m.cursor_position.y))
        elif k == 'misc':
            u = m.misc.WhichOneof('union')
            if u == 'close_reason': log('CLOSE', m.misc.close_reason)
            elif u == 'switch_display': d = m.misc.switch_display; log('SWITCH', d.display, d.x, d.y, d.width, d.height)
        elif k == 'peer_info' and len(m.peer_info.displays): s.set(m.peer_info.displays); log('PEERINFO', s.disp)
        return m
    def set(s, ds): s.disp = [(d.x, d.y, d.width, d.height, d.scale or 1.0, d.name, d.cursor_embedded) for d in ds]
    def send(s, m): s.sock.sendall(frame(m.SerializeToString()))
    def pump(s, t):
        end = time.time() + t
        while time.time() < end:
            try: s.recv(min(0.3, max(0.02, end - time.time())))
            except TimeoutError: pass
def login(c, wait):
    while True:
        m = c.recv(20)
        if m.WhichOneof('union') == 'hash': break
    first = hashlib.sha256(os.environ['RD_PW'].encode() + m.hash.salt.encode()).digest()
    lr = pb.LoginRequest(username='127.0.0.1', password=hashlib.sha256(first + m.hash.challenge.encode()).digest(), my_id='e2eprobe', my_name='e2eprobe', session_id=secrets.randbits(63)+1, version='1.5.5', my_platform='Windows',
        option=pb.OptionMessage(supported_decoding=pb.SupportedDecoding(ability_vp8=1, prefer=pb.SupportedDecoding.VP8), disable_audio=pb.OptionMessage.Yes, show_remote_cursor=pb.OptionMessage.Yes))
    c.send(pb.Message(login_request=lr)); end = time.time() + wait
    while time.time() < end:
        try: m = c.recv(1)
        except TimeoutError: continue
        if m.WhichOneof('union') == 'login_response':
            r = m.login_response
            if r.WhichOneof('union') == 'error': log('LOGIN error:', r.error); return False
            c.set(r.peer_info.displays); log('LOGIN ok', r.peer_info.version, 'displays', c.disp, 'current', r.peer_info.current_display); return True
    log('LOGIN no answer'); return False
PTS = ((.08, .12), (.55, .62), (.94, .9))
def shows(p):
    if p is None: return 'nothing'
    a = p.to_ndarray(format='rgb24'); H, W, _ = a.shape; m = a[int(H*.33):int(H*.37), int(W*.33):int(W*.37)].reshape(-1, 3).mean(0)
    return 'V1' if m[0] > 180 and m[2] < 90 else 'V2' if m[2] > 180 and m[1] < 90 else 'neither %s' % m.round()
def mouse(c, mask, x, y, t): c.send(pb.Message(mouse_event=pb.MouseEvent(mask=mask, x=x, y=y))); c.pump(t)
def cursor(c, i, fx, fy):
    """Where the pointer is in the picture, against where the controller pointed: difference to a picture with the pointer elsewhere."""
    a = c.pic.get(i)
    return None if a is None else a.to_ndarray(format='gray').astype(int)
def click(c, i, fx, fy, tag):
    x, y, w, h, sc, *_ = c.disp[i]; X = x + round(fx * (int(w / sc) - 1)); Y = y + round(fy * (int(h / sc) - 1))
    before = cursor(c, i, fx, fy); mouse(c, 0, X, Y, 0.9); after = cursor(c, i, fx, fy); where = '-'
    if before is not None and after is not None and before.shape == after.shape:
        H, W = after.shape; px, py = fx * (W - 1), fy * (H - 1); ch = np.abs(after - before) > 60; ys, xs = np.nonzero(ch)
        near = (np.abs(xs - px) < 70) & (np.abs(ys - py) < 70)
        where = 'cursor in picture at %+d,%+d' % (xs[near].min() - round(px), ys[near].min() - round(py)) if near.sum() > 8 else 'no cursor there, changes: %d px %s' % (len(xs), (xs.min(), ys.min(), xs.max(), ys.max()) if len(xs) else '')
    now = time.time(); mouse(c, 9, X, Y, 0.12); mouse(c, 10, X, Y, 0.35)
    print('SENT %.2f %s display %d frac %.2f %.2f xy %d %d | %s' % (now, tag, i, fx, fy, X, Y, where), flush=True)
def show(c, ids):
    for i in ids: c.pic.pop(i, None)
    if len(ids) == 1 and len(c.disp) > 1: c.send(pb.Message(misc=pb.Misc(switch_display=pb.SwitchDisplay(display=ids[0]))))
    if len(c.disp) > 1: c.send(pb.Message(misc=pb.Misc(capture_displays=pb.CaptureDisplays(set=ids))))
    for i in ids: c.send(pb.Message(misc=pb.Misc(refresh_video_display=i)))
    end = time.time() + 12; c.pump(2)
    while time.time() < end and any(i not in c.pic for i in ids): c.pump(0.5)
name = sys.argv[1]; c = None
for step in [x.strip() for x in sys.argv[2].split(';') if x.strip()]:
    op, *a = step.split()
    try:
        if op == 'login':
            c = Conn()
            if not login(c, float(a[0].split('=')[1])): sys.exit(1)
            c.pump(4)
        elif op == 'each':
            for i in range(len(c.disp)):
                show(c, [i])
                mouse(c, 0, c.disp[i][0] + 400, c.disp[i][1] + 300, 1.5); p = c.pic.get(i); print('SHOW display %d %s picture %s shows %s' % (i, c.disp[i], (p.width, p.height) if p else None, shows(p)), flush=True)
                if p: p.to_image().save('out/%s-d%d.png' % (name, i))
                for f in PTS: click(c, i, *f, 'alone')
        elif op == 'both':
            n = dict(c.n); show(c, list(range(len(c.disp)))); mouse(c, 0, c.disp[0][0] + 300, c.disp[0][1] + 300, 1); mouse(c, 0, c.disp[1][0] + 300, c.disp[1][1] + 300, 1)
            for i in range(len(c.disp)): print('SHOW both display %d picture %s shows %s frames +%d' % (i, (c.pic[i].width, c.pic[i].height) if i in c.pic else None, shows(c.pic.get(i)), c.n.get(i, 0) - n.get(i, 0)), flush=True)
            for f in PTS:
                for i in range(len(c.disp)): click(c, i, *f, 'both')
        elif op == 'tog':
            n = dict(c.n)
            for i in range(len(c.disp)): click(c, i, .7, .7, 'toggle')
            c.pump(3); print('AFTER A CHANGE', ' '.join('display %d: %s, frames +%d;' % (i, 'picture' if i in c.pic else 'NO PICTURE', c.n.get(i, 0) - n.get(i, 0)) for i in range(len(c.disp))), flush=True)
        elif op == 'stat':
            n = dict(c.n); c.pump(float(a[0])); print('STAT', ' '.join('display %d: %s, frames +%d;' % (i, 'picture' if i in c.pic else 'NO PICTURE', c.n.get(i, 0) - n.get(i, 0)) for i in range(len(c.disp))), flush=True)
        elif op == 'listen':
            c.cur = []; end = time.time() + float(a[0]); print('LISTEN %.2f' % time.time(), flush=True); last = None
            while time.time() < end:
                c.pump(0.1)
                if c.cur and c.cur[-1] != last: last = c.cur[-1]; print('CUR %.2f %d %d' % (time.time(), *last), flush=True)
        elif op == 'close':
            log('cursor_position messages', len(c.cur), c.cur[-3:]); c.send(pb.Message(misc=pb.Misc(close_reason=''))); c.sock.close()
    except (EOFError, OSError) as e: log(step, 'connection ended:', e); sys.exit(1)
