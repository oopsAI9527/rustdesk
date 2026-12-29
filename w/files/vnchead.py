#!/usr/bin/env python3
# vnchead.py <port> <w> <h>: sets the size of the QEMU head behind this VNC port and keeps the connection
import socket, struct, sys, time
s = socket.create_connection(('127.0.0.1', int(sys.argv[1]))); w, h = int(sys.argv[2]), int(sys.argv[3])
def rd(n):
    b = b''
    while len(b) < n:
        c = s.recv(n - len(b))
        if not c: raise SystemExit('closed')
        b += c
    return b
rd(12); s.sendall(b'RFB 003.008\n'); n = rd(1)[0]; rd(n); s.sendall(b'\x01'); rd(4); s.sendall(b'\x01'); rd(20); rd(struct.unpack('>I', rd(4))[0])
s.sendall(struct.pack('>BxHii', 2, 2, -308, 0)); time.sleep(0.5)
def size(): s.sendall(struct.pack('>BxHHBxIHHHHI', 251, w, h, 1, 0, 0, 0, w, h, 0))
s.sendall(struct.pack('>BBHHHH', 3, 0, 0, 0, 16, 16)); time.sleep(0.5); size(); print('size sent', w, h, flush=True); s.settimeout(5)
t = time.time()
while True:
    try:
        if not s.recv(1 << 16): break
    except socket.timeout: pass
    if time.time() - t > 20: t = time.time(); size()
