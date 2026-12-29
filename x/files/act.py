import os, struct, subprocess, sys, time
import rd, message_pb2 as pb
NAME = os.environ.get('BOX', 'box')
def box(cmd, d=':87', user='u', timeout=25):
    try: return subprocess.run(['docker', 'exec', '-u', user, '-e', 'DISPLAY=' + d, NAME, 'bash', '-c', cmd], capture_output=True, text=True, timeout=timeout).stdout
    except subprocess.TimeoutExpired: return 'TIMEOUT'
class C(rd.Conn):
    def __init__(self, platform='Linux', **kw):
        super().__init__(**kw); self.data = []; self.clips = []; self.audio = 0; self.info = None; self.boxes = []
    def recv(self, t):
        m = super().recv(t); k = m.WhichOneof('union')
        if k == 'video_frame' and m.video_frame.WhichOneof('union') == 'vp8s': self.data += [f.data for f in m.video_frame.vp8s.frames]
        elif k == 'clipboard': self.clips.append(m.clipboard)
        elif k == 'multi_clipboards': self.clips += list(m.multi_clipboards.clipboards)
        elif k == 'audio_frame': self.audio += 1
        elif k == 'login_response' and m.login_response.WhichOneof('union') == 'peer_info': self.info = m.login_response.peer_info
        elif k == 'message_box': self.boxes.append((m.message_box.title, m.message_box.text))
        return m
    def mouse(self, mask, x, y, h=0.08): self.send(pb.Message(mouse_event=pb.MouseEvent(mask=mask, x=x, y=y))); self.hold(h)
    def click(self, x, y, b=1): self.mouse(0, x, y); self.mouse(b << 3 | 1, x, y); self.mouse(b << 3 | 2, x, y)
    def key(self, mode=pb.Legacy, h=0.05, **kw):
        for down in (True, False): self.send(pb.Message(key_event=pb.KeyEvent(down=down, mode=mode, **kw))); self.hold(h)
    def type(self, s, **kw):
        for ch in s: self.key(chr=ord(ch), **kw)
    def ret(self): self.key(control_key=pb.Return)
    def pic(self, tag, since=0):
        data = self.data[since:]
        if not data: print('  picture', tag, ': no frames'); return
        p = '/tmp/%s.ivf' % tag
        with open(p, 'wb') as o:
            o.write(b'DKIF' + struct.pack('<HH4sHHIIII', 0, 32, b'VP80', 1920, 1080, 30, 1, len(data), 0))
            for i, d in enumerate(data): o.write(struct.pack('<IQ', len(d), i) + d)
        os.makedirs(os.environ['OUT'], exist_ok=True); f = os.environ['OUT'] + '/%s.png' % tag
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', p, '-update', '1', '-fps_mode', 'passthrough', f])
        print('  picture', tag, subprocess.run(['identify', '-format', '%wx%h %k colours mean=%[fx:mean]', f], capture_output=True, text=True).stdout, 'frames', len(data))
def connect(**kw):
    c = C(**kw)
    try: c.log_in()
    except Exception as e: print('  LOGIN FAILED:', repr(e), c.end or ''); return None
    return c
