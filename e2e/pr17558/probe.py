"""Direct-IP RustDesk controller for the PR #17558 e2e: one session that turns privacy mode 2 on and off.

It records what the controller receives (display info, decoded frame size) and, at the same moments,
the host's display state as Win32 reports it. The password comes from RD_PW, never argv.
usage: probe.py <case> <out dir>
"""
import hashlib
import json
import os
import secrets
import socket
import sys
import time

import av

import disp
import message_pb2 as pb

IMPL = "privacy_mode_impl_virtual_display"
STATES = {v: k for k, v in pb.BackNotification.PrivacyModeState.items()}


def frame(data):
    n = len(data)
    for size, tag in ((0x3F, 0), (0x3FFF, 1), (0x3FFFFF, 2)):
        if n <= size:
            return ((n << 2) | tag).to_bytes(tag + 1, "little") + data
    return ((n << 2) | 3).to_bytes(4, "little") + data


class Conn:
    def __init__(self):
        self.sock = socket.create_connection(("127.0.0.1", 21118), timeout=10)
        self.buf = b""
        self.dec = av.CodecContext.create("vp8", "r")
        self.last = None
        self.frames = 0
        self.events = []
        self.privacy = []

    def _need(self, n, deadline):
        while len(self.buf) < n:
            left = deadline - time.time()
            if left <= 0:
                raise TimeoutError
            self.sock.settimeout(left)
            chunk = self.sock.recv(1 << 20)
            if not chunk:
                raise EOFError("peer closed the connection")
            self.buf += chunk

    def recv(self, timeout):
        deadline = time.time() + timeout
        self._need(1, deadline)
        head = (self.buf[0] & 3) + 1
        self._need(head, deadline)
        n = int.from_bytes(self.buf[:head], "little") >> 2
        self._need(head + n, deadline)
        msg = pb.Message()
        msg.ParseFromString(self.buf[head:head + n])
        self.buf = self.buf[head + n:]
        kind = msg.WhichOneof("union")
        if kind == "video_frame" and msg.video_frame.WhichOneof("union") == "vp8s":
            for f in msg.video_frame.vp8s.frames:
                self.frames += 1
                try:
                    for pic in self.dec.decode(av.Packet(f.data)):
                        self.last = pic
                except av.error.FFmpegError:
                    pass
        elif kind == "test_delay" and not msg.test_delay.from_client:
            self.send(msg)
        elif kind == "peer_info":
            self.events.append({"t": round(time.time(), 1), "peer_info": displays(msg.peer_info)})
        elif kind == "misc":
            mk = msg.misc.WhichOneof("union")
            if mk == "switch_display":
                s = msg.misc.switch_display
                self.events.append({"t": round(time.time(), 1), "switch_display": f"{s.width}x{s.height}",
                                    "display": s.display})
            elif mk == "back_notification":
                bn = msg.misc.back_notification
                if bn.WhichOneof("union") == "privacy_mode_state":
                    self.privacy.append({"t": round(time.time(), 1), "state": STATES[bn.privacy_mode_state],
                                         "details": bn.details, "impl": bn.impl_key})
        return msg

    def send(self, msg):
        self.sock.sendall(frame(msg.SerializeToString()))

    def pump(self, seconds, until=None):
        deadline = time.time() + seconds
        while time.time() < deadline:
            if until and until():
                return True
            try:
                self.recv(min(0.5, max(0.05, deadline - time.time())))
            except TimeoutError:
                pass
        return bool(until and until())


def displays(pi):
    return [f"{d.width}x{d.height}@{d.x},{d.y}" for d in pi.displays]


def main():
    case, out_dir = sys.argv[1:3]
    os.makedirs(out_dir, exist_ok=True)
    out = {"case": case, "host_before": disp.state()}

    def picture(name):
        if c.last is None:
            out[f"frame_{name}"] = None
            return
        out[f"frame_{name}"] = f"{c.last.width}x{c.last.height}"
        c.last.to_image().save(os.path.join(out_dir, f"{case}-{name}.png"))

    def refresh():
        c.send(pb.Message(misc=pb.Misc(refresh_video=True)))

    def toggle(on):
        n = len(c.privacy)
        c.send(pb.Message(misc=pb.Misc(toggle_privacy_mode=pb.TogglePrivacyMode(impl_key=IMPL, on=on))))
        t = time.time()
        c.pump(150, lambda: len(c.privacy) > n)
        out[f"privacy_{'on' if on else 'off'}"] = c.privacy[n:] or "no reply"
        out[f"seconds_to_{'on' if on else 'off'}"] = round(time.time() - t, 1)

    c = Conn()
    try:
        while True:
            msg = c.recv(20)
            if msg.WhichOneof("union") == "hash":
                break
        first = hashlib.sha256(os.environ["RD_PW"].encode() + msg.hash.salt.encode()).digest()
        c.send(pb.Message(login_request=pb.LoginRequest(
            username="127.0.0.1", password=hashlib.sha256(first + msg.hash.challenge.encode()).digest(),
            my_id="e2eprobe", my_name="e2eprobe", session_id=secrets.randbits(63) + 1, version="1.5.5",
            my_platform="Linux",
            option=pb.OptionMessage(supported_decoding=pb.SupportedDecoding(ability_vp8=1,
                                                                           prefer=pb.SupportedDecoding.VP8),
                                    disable_audio=pb.OptionMessage.Yes))))
        deadline = time.time() + 30
        while True:
            msg = c.recv(max(1, deadline - time.time()))
            if msg.WhichOneof("union") == "login_response":
                lr = msg.login_response
                if lr.WhichOneof("union") == "error":
                    out["login"] = "error: " + lr.error
                    raise SystemExit
                out["login"] = "ok"
                out["peer_displays"] = displays(lr.peer_info)
                break
        c.pump(4)
        picture("before")

        toggle(True)
        if any(p["state"] == "PrvOnSucceeded" for p in out["privacy_on"] if isinstance(p, dict)):
            c.pump(2)
            out["host_on_2s"] = disp.state()
            c.pump(6)
            refresh()
            c.pump(4)
            out["host_on_12s"] = disp.state()
            picture("on")
            out["events_on"] = c.events
            c.events = []
            toggle(False)
            c.pump(6)
            refresh()
            c.pump(4)
            picture("off")
            out["events_off"] = c.events
        out["host_after"] = disp.state()
        c.send(pb.Message(misc=pb.Misc(close_reason="e2e case done")))
        try:
            c.pump(1)
        except EOFError:
            pass
    except SystemExit:
        pass
    except Exception as e:  # report, do not hide
        out["error"] = f"{type(e).__name__}: {e}"
    out["frames"] = c.frames
    print(json.dumps(out), flush=True)


if __name__ == "__main__":
    main()
