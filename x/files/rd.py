"""A small direct-IP controller. The password comes from RD_PW."""
import hashlib, os, secrets, socket, time
import message_pb2 as pb


def enc(data):
    n = len(data)
    for size, tag in ((0x3F, 0), (0x3FFF, 1), (0x3FFFFF, 2)):
        if n <= size:
            return ((n << 2) | tag).to_bytes(tag + 1, 'little') + data
    return ((n << 2) | 3).to_bytes(4, 'little') + data


class Conn:
    def __init__(self, port=21118):
        self.sock = socket.create_connection((os.environ.get('RD_HOST', '127.0.0.1'), port), timeout=10)
        self.buf, self.frames, self.end, self.login = b'', 0, None, None

    def need(self, n, deadline):
        while len(self.buf) < n:
            left = deadline - time.time()
            if left <= 0:
                raise TimeoutError
            self.sock.settimeout(left)
            chunk = self.sock.recv(1 << 20)
            if not chunk:
                raise EOFError
            self.buf += chunk

    def recv(self, timeout):
        deadline = time.time() + timeout
        self.need(1, deadline)
        head = (self.buf[0] & 3) + 1
        self.need(head, deadline)
        n = int.from_bytes(self.buf[:head], 'little') >> 2
        self.need(head + n, deadline)
        msg = pb.Message()
        msg.ParseFromString(self.buf[head:head + n])
        self.buf = self.buf[head + n:]
        kind = msg.WhichOneof('union')
        if kind == 'video_frame':
            self.frames += 1
        elif kind == 'test_delay' and not msg.test_delay.from_client:
            self.send(msg)
        elif kind == 'misc' and msg.misc.WhichOneof('union') == 'close_reason':
            self.end = 'told: ' + msg.misc.close_reason
        return msg

    def send(self, msg):
        self.sock.sendall(enc(msg.SerializeToString()))

    def log_in(self, kind='desktop', my_id='e2eprobe', port=0):
        while True:
            msg = self.recv(20)
            if msg.WhichOneof('union') == 'hash':
                break
        first = hashlib.sha256(os.environ['RD_PW'].encode() + msg.hash.salt.encode()).digest()
        lr = pb.LoginRequest(
            username='127.0.0.1', password=hashlib.sha256(first + msg.hash.challenge.encode()).digest(),
            my_id=my_id, my_name=my_id, session_id=secrets.randbits(63) + 1, version='1.5.5', my_platform='Linux',
            option=pb.OptionMessage(supported_decoding=pb.SupportedDecoding(ability_vp8=1, prefer=pb.SupportedDecoding.VP8),
                                    disable_audio=pb.OptionMessage.Yes))
        if kind == 'file':
            lr.file_transfer.SetInParent()
        elif kind == 'camera':
            lr.view_camera.SetInParent()
        elif kind == 'forward':
            lr.port_forward.host = '127.0.0.1'; lr.port_forward.port = port
        self.send(pb.Message(login_request=lr))
        while True:
            msg = self.recv(40)
            if msg.WhichOneof('union') == 'login_response':
                if msg.login_response.WhichOneof('union') == 'error':
                    raise RuntimeError('login: ' + msg.login_response.error)
                self.login = time.time()
                return

    def hold(self, seconds):
        """Reads for that long. Returns None, or how and when the host ended the session."""
        end = time.time() + seconds
        while time.time() < end:
            try:
                self.recv(min(0.5, max(0.05, end - time.time())))
            except TimeoutError:
                continue
            except (EOFError, OSError) as e:
                return (self.end or 'closed without a reason', round(time.time() - self.login, 2))
        return None

    def close(self):
        """What the RustDesk controller does when its window is closed or it reconnects."""
        try:
            self.send(pb.Message(misc=pb.Misc(close_reason='')))
        except OSError:
            pass
        self.sock.close()


