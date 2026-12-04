#!/usr/bin/env python3
# usage: qemu-mon.py SOCK CMD...  : send HMP commands to a QEMU monitor socket, print replies
import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(1); time.sleep(.3)
def rd():
    out=b''
    try:
        while True:
            c=s.recv(65536)
            if not c: break
            out+=c
    except Exception: pass
    return out.decode(errors='replace')
rd()
for c in sys.argv[2:]:
    s.send((c+'\n').encode()); time.sleep(1.2); print('>>',c); print(rd())
