"""A stand-in for a Windows host: accepts the controller, shows one VP8 picture, writes down the key events."""
import os, socket, struct, sys, threading, time
import message_pb2 as pb
from rd import enc
OUT = open(sys.argv[1], 'a', buffering=1)
ivf = open(sys.argv[2], 'rb').read(); n = struct.unpack('<I', ivf[32:36])[0]; key = ivf[44:44 + n]
srv = socket.create_server(('0.0.0.0', 21118))
def serve(s):
    lock = threading.Lock(); buf = b''
    def send(m):
        with lock: s.sendall(enc(m.SerializeToString()))
    def video():
        pts = 0
        try:
            while True:
                m = pb.Message(); f = m.video_frame.vp8s.frames.add(); f.data = key; f.key = True; f.pts = pts; pts += 1000; send(m); time.sleep(1)
        except OSError: pass
    m = pb.Message(); m.hash.salt = 'abcdef'; m.hash.challenge = 'ghijkl'; send(m)
    while True:
        d = s.recv(1 << 16)
        if not d: return
        buf += d
        while buf:
            h = (buf[0] & 3) + 1
            if len(buf) < h: break
            n = int.from_bytes(buf[:h], 'little') >> 2
            if len(buf) < h + n: break
            m = pb.Message(); m.ParseFromString(buf[h:h + n]); buf = buf[h + n:]; k = m.WhichOneof('union')
            if k == 'login_request':
                OUT.write(f'login version={m.login_request.version} platform={m.login_request.my_platform}\n')
                r = pb.Message(); p = r.login_response.peer_info; p.username = 'win'; p.hostname = 'win'; p.platform = 'Windows'; p.version = os.environ.get('FAKE_VERSION', '1.5.5'); p.sas_enabled = False
                x = p.displays.add(); x.width = 1024; x.height = 768; x.name = '\\\\.\\DISPLAY1'; x.online = True; send(r); threading.Thread(target=video, daemon=True).start()
            elif k == 'key_event':
                e = m.key_event; u = e.WhichOneof('union'); mods = ','.join(pb.ControlKey.Name(c) for c in e.modifiers)
                OUT.write(f"key mode={pb.KeyboardMode.Name(e.mode)} {u}={getattr(e, u) if u else ''} {'press' if e.press else 'down' if e.down else 'up'} [{mods}]\n")
while True:
    c, _ = srv.accept(); threading.Thread(target=serve, args=(c,), daemon=True).start()
