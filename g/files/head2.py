"""Plugs in the second output of the guest: asks QEMU's VNC server on head 1 for 1920x1080 and stays connected."""
import socket, struct, time
s = socket.create_connection(('127.0.0.1', 5901)); f = s.makefile('rb')
f.read(12); s.sendall(b'RFB 003.008\n'); n = f.read(1)[0]; f.read(n); s.sendall(b'\x01'); f.read(4); s.sendall(b'\x01')
f.read(20); s.sendall(b''); n = struct.unpack('>I', f.read(4))[0]; f.read(n)
s.sendall(struct.pack('>BBHiii', 2, 0, 3, 0, -308, -223))
s.sendall(struct.pack('>BBHHBBIHHHHI', 251, 0, 1920, 1080, 1, 0, 1, 0, 0, 1920, 1080, 0)); print('second output requested', flush=True)
while True:
    s.sendall(struct.pack('>BBHHHH', 3, 1, 0, 0, 16, 16)); s.settimeout(5)
    try: s.recv(1 << 20)
    except TimeoutError: pass
    time.sleep(2)
