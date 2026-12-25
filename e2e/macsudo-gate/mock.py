#!/usr/bin/env python3
# Two API endpoints for the e2e: a plain-HTTP "self-hosted" one, and a TLS one that answers for the
# default public API host, which /etc/hosts points at this machine. One JSON line per request;
# never the token, the id or the key themselves.
# usage: mock.py <log> <token> <self-hosted port> <tls port> <cert> <key>
import base64
import hashlib
import json
import socket
import ssl
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG, TOKEN, SELF_PORT, TLS_PORT, CERT, KEY = sys.argv[1:7]
lock = threading.Lock()


def log(**kw):
    kw["t"] = time.strftime("%H:%M:%S")
    with lock, open(LOG, "a") as f:
        f.write(json.dumps(kw) + "\n")


def handler(srv):
    class H(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *a):
            pass

        def reply(self, body=b"", code=200):
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            log(srv=srv, ev="get", path=self.path.split("?")[0])
            self.reply(b"", 404)

        def do_POST(self):
            n = int(self.headers.get("Content-Length") or 0)
            raw = self.rfile.read(n) if n else b""
            e = dict(
                srv=srv,
                ev="post",
                path=self.path.split("?")[0],
                token_ok=self.headers.get("Authorization") == "Bearer " + TOKEN,
            )
            try:
                j = json.loads(raw or b"{}")
                e["has_id"] = bool(j.get("id"))
                if "pk" in j:
                    e["pk_sha256"] = hashlib.sha256(base64.b64decode(j["pk"])).hexdigest()
            except Exception:
                pass
            log(**e)
            if self.path == "/api/devices/deploy":
                self.reply(b'{"result":"OK"}')
            elif self.path == "/api/devices/cli":
                self.reply(b"")
            else:
                self.reply(b"", 404)

    return H


def serve(addr, family, srv, tls):
    class S(ThreadingHTTPServer):
        address_family = family
        daemon_threads = True

    s = S(addr, handler(srv))
    if tls:
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(CERT, KEY)

        def sni(sock, name, c):
            log(srv=srv, ev="sni", name=name)

        ctx.sni_callback = sni
        s.socket = ctx.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()


serve(("127.0.0.1", int(SELF_PORT)), socket.AF_INET, "self-hosted", False)
serve(("127.0.0.1", int(TLS_PORT)), socket.AF_INET, "default", True)
try:
    serve(("::1", int(TLS_PORT)), socket.AF_INET6, "default", True)
except Exception as err:
    log(srv="default", ev="note", note="no ::1 listener: %s" % err)
log(ev="ready")
while True:
    time.sleep(3600)
