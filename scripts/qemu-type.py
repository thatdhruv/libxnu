#!/usr/bin/env python3
# usage: qemu-type.py SOCK "text"  : type text then Enter into the guest through the QEMU monitor (sendkey)
import socket,sys,time
KEY={' ':'spc','-':'minus','=':'equal','_':'shift-minus','.':'dot','/':'slash'}
s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(.2); time.sleep(.3)
for ch in sys.argv[2]+'\n':
    k='ret' if ch=='\n' else KEY.get(ch, ch)
    s.send(f'sendkey {k}\n'.encode()); time.sleep(.15)
    try: s.recv(65536)
    except Exception: pass
