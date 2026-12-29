#!/usr/bin/env python3
"""wlctl.py <name> "<step>; <step>; ..." : direct-IP controller. Password in RD_PW, port in RD_PORT."""
import hashlib, os, secrets, socket, sys, time
import av, message_pb2 as pb
from PIL import Image
T0 = time.time()
def log(*a): print('%6.1f' % (time.time() - T0), *a, flush=True)
BARS = [(255,255,255),(255,255,0),(0,255,255),(0,255,0),(255,0,255),(255,0,0),(0,0,255),(128,128,128)]
def frame(data):
    n = len(data)
    for size, tag in ((0x3F, 0), (0x3FFF, 1), (0x3FFFFF, 2)):
        if n <= size: return ((n << 2) | tag).to_bytes(tag + 1, 'little') + data
    return ((n << 2) | 3).to_bytes(4, 'little') + data
class Conn:
    def __init__(s):
        s.sock = socket.create_connection(('127.0.0.1', int(os.environ.get('RD_PORT', 21118))), timeout=10)
        s.buf = b''; s.dec = None; s.pic = None; s.frames = 0; s.cnt = []; s.track = False; s.clips = []; s.files = []; s.kind = None; s.bytes = 0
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
        m = pb.Message(); m.ParseFromString(s.buf[h:h+n]); s.buf = s.buf[h+n:]
        k = m.WhichOneof('union')
        if k == 'video_frame':
            v = m.video_frame; kind = v.WhichOneof('union')
            if kind != s.kind:
                log('video', kind, 'display', v.display); s.kind = kind
                s.dec = av.CodecContext.create({'vp8s':'vp8','vp9s':'vp9','h264s':'h264','h265s':'hevc','av1s':'libdav1d'}[kind], 'r')
            for f in getattr(v, kind).frames:
                s.frames += 1; s.bytes += len(f.data)
                try:
                    for p in s.dec.decode(av.Packet(f.data)):
                        s.pic = p
                        if s.track: s.cnt.append((time.time(), counter(p.to_image()), mean(p)))
                except av.error.FFmpegError as e: log('decode', e)
        elif k == 'test_delay' and not m.test_delay.from_client: s.send(m)
        elif k == 'message_box': log('MSGBOX', m.message_box.msgtype, '|', m.message_box.title, '|', m.message_box.text)
        elif k == 'clipboard': s.clips.append(bytes(m.clipboard.content[:60])); log('CLIP', m.clipboard.compress, m.clipboard.content[:60])
        elif k == 'multi_clipboards':
            for c in m.multi_clipboards.clipboards: s.clips.append(bytes(c.content[:60])); log('CLIP', c.format, c.compress, c.content[:60])
        elif k == 'file_response': s.files.append(m.file_response); r = m.file_response; log('FILES', r.WhichOneof('union'), (r.dir.path, len(r.dir.entries), [e.name for e in r.dir.entries[:6]]) if r.WhichOneof('union') == 'dir' else str(r)[:200])
        elif k == 'misc':
            u = m.misc.WhichOneof('union')
            if u == 'close_reason': log('CLOSE', m.misc.close_reason)
            elif u in ('switch_display',): d = m.misc.switch_display; log('SWITCH', d.display, d.x, d.y, d.width, d.height, 'embedded cursor', d.cursor_embedded)
            elif u == 'permission_info': pass
        elif k == 'peer_info': log('PEERINFO', [(d.x, d.y, d.width, d.height, d.name, d.scale) for d in m.peer_info.displays])
        return m
    def send(s, m): s.sock.sendall(frame(m.SerializeToString()))
    def pump(s, t):
        end = time.time() + t
        while time.time() < end:
            try: s.recv(min(0.3, max(0.02, end - time.time())))
            except TimeoutError: pass
def mean(p):
    return p.reformat(16, 9, 'gray').to_ndarray().mean()
def cell(im, x, y, r=4):
    W, H = im.size; x = min(max(int(x), r), W-r-1); y = min(max(int(y), r), H-r-1)
    b = im.crop((x-r, y-r, x+r, y+r)).resize((1, 1), Image.BOX); return b.getpixel((0, 0))
def counter(im):
    W, H = im.size; v = 0
    for i in range(16): v = v * 2 + (1 if sum(cell(im, W*(i+0.5)/16, H/2)) > 384 else 0)
    return v
def check(im):
    W, H = im.size
    name = lambda c: 'red' if c[0]>150 and c[1]<110 and c[2]<110 else 'green' if c[1]>150 and c[0]<110 and c[2]<110 else 'blue' if c[2]>150 and c[0]<110 and c[1]<110 else 'white' if min(c)>180 else str(c)
    log('picture', '%dx%d' % (W, H), 'corners TL TR BL BR =', [name(cell(im, x, y)) for x, y in ((50,50),(W-50,50),(50,H-50),(W-50,H-50))], '(want red green blue white)')
    got = [cell(im, W*(i+0.5)/8, H*0.75) for i in range(8)]
    log('bars worst channel error', max(abs(a-b) for g, w in zip(got, BARS) for a, b in zip(g, w)), 'got', got)
def login(c, args):
    while True:
        m = c.recv(20)
        if m.WhichOneof('union') == 'hash': break
    first = hashlib.sha256(os.environ['RD_PW'].encode() + m.hash.salt.encode()).digest()
    codec = next((a[6:] for a in args if a.startswith('codec=')), 'vp8')
    sd = {'vp8': dict(ability_vp8=1, prefer=pb.SupportedDecoding.VP8), 'vp9': dict(ability_vp9=1, prefer=pb.SupportedDecoding.VP9), 'h264': dict(ability_h264=1, ability_vp9=1, prefer=pb.SupportedDecoding.H264), 'av1': dict(ability_av1=1, ability_vp9=1, prefer=pb.SupportedDecoding.AV1)}[codec]
    lr = pb.LoginRequest(username='127.0.0.1', password=hashlib.sha256(first + m.hash.challenge.encode()).digest(), my_id='e2eprobe', my_name='e2eprobe', session_id=secrets.randbits(63)+1,
        version='1.5.5', my_platform='Android' if 'android' in args else 'Linux', option=pb.OptionMessage(supported_decoding=pb.SupportedDecoding(**sd), disable_audio=pb.OptionMessage.Yes, show_remote_cursor=pb.OptionMessage.Yes))
    if 'file' in args: lr.file_transfer.dir = ''; lr.file_transfer.show_hidden = False
    c.send(pb.Message(login_request=lr)); end = time.time() + float(next((a[5:] for a in args if a.startswith('wait=')), 60))
    while time.time() < end:
        try: m = c.recv(1)
        except TimeoutError: continue
        if m.WhichOneof('union') == 'login_response':
            r = m.login_response
            if r.WhichOneof('union') == 'error': log('LOGIN error:', r.error); return False
            p = r.peer_info; log('LOGIN ok', p.platform, p.version, 'displays', [(d.x, d.y, d.width, d.height, d.name, d.scale) for d in p.displays], 'current', p.current_display); return True
    log('LOGIN no answer'); return False
def key(c, **kw): c.send(pb.Message(key_event=pb.KeyEvent(**kw))); c.pump(0.06)
name = sys.argv[1]; c = None
import re
for step in [x.strip() for x in re.split(r';\s+', sys.argv[2]) if x.strip()]:
    op, _, rest = step.partition(' '); a = rest.split()
    try:
        if op == 'login':
            c = Conn()
            if not login(c, a): c = None
        elif op == 'sleep': (c.pump(float(a[0])) if c else time.sleep(float(a[0])))
        elif c is None: log('no connection:', step)
        elif op == 'shot':
            c.pump(0.5)
            if c.pic is None: log('no picture, frames', c.frames)
            else: im = c.pic.to_image(); im.save('out/%s-%s.png' % (name, a[0])); log('shot', a[0], im.size, 'frames', c.frames)
        elif op == 'check': check(c.pic.to_image()) if c.pic else log('no picture, frames', c.frames)
        elif op == 'frames': f, b = c.frames, c.bytes; c.pump(float(a[0])); log('frames in %s s:' % a[0], c.frames - f, 'bytes', c.bytes - b)
        elif op == 'track':
            c.track = True; c.cnt = []; c.pump(float(a[0])); c.track = False; v = [x[1] for x in c.cnt]
            back = [(i, v[i-1], v[i]) for i in range(1, len(v)) if v[i] < v[i-1]]; log('tracked frames', len(v), 'counter', v[:1], '->', v[-1:], 'steps back', len(back), back[:5], 'black frames', sum(1 for x in c.cnt if x[2] < 12))
        elif op == 'move': c.send(pb.Message(mouse_event=pb.MouseEvent(mask=0, x=int(a[0]), y=int(a[1])))); c.pump(0.25)
        elif op == 'click':
            for mk in (0, 9, 10): c.send(pb.Message(mouse_event=pb.MouseEvent(mask=mk, x=int(a[0]), y=int(a[1])))); c.pump(0.2)
        elif op == 'map':
            for k in a[0].split(','):
                for dn in (True, False): key(c, down=dn, mode=pb.Map, chr=int(k))
        elif op == 'android':   # what the Android soft keyboard sends: one legacy press per character
            for ch in rest: key(c, press=True, mode=pb.Legacy, **({'control_key': pb.Space} if ch == ' ' else {'chr': ord(ch)}))
        elif op == 'seq': key(c, press=True, mode=pb.Legacy, seq=rest)
        elif op == 'enter': key(c, press=True, mode=pb.Legacy, control_key=pb.Return)
        elif op == 'clip': c.send(pb.Message(clipboard=pb.Clipboard(content=rest.encode(), format=pb.ClipboardFormat.Text))); c.pump(1.5)
        elif op == 'files': c.send(pb.Message(file_action=pb.FileAction(read_dir=pb.ReadDir(path=rest, include_hidden=False)))); c.pump(3)
        elif op == 'display': c.send(pb.Message(misc=pb.Misc(switch_display=pb.SwitchDisplay(display=int(a[0]))))); c.pump(1)
        elif op == 'refresh': c.send(pb.Message(misc=pb.Misc(refresh_video=True))); c.pump(1.5)
        elif op == 'close':
            c.send(pb.Message(misc=pb.Misc(close_reason='')));  c.sock.close(); c = None; log('closed')
        else: log('unknown step', step)
    except (EOFError, OSError) as e: log(step, 'connection ended:', e); c = None
