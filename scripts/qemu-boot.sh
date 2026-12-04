#!/bin/bash
# Run INSIDE libxnu-boot (docker run --device /dev/kvm): boot a disk image, log COM1, screendump after N seconds.
# usage: qemu-boot.sh DISK.img SECONDS OUTPREFIX
D=$1; S=${2:-20}; P=${3:-/work/out/qemu}
rm -f $P.serial $P.ppm /tmp/mon.sock
qemu-system-x86_64 -enable-kvm -cpu Penryn,+sse4.1,vendor=GenuineIntel -machine q35 -m 2048 -smp 1 \
  -drive file="$D",format=raw,if=ide -vga std -display none \
  -serial file:$P.serial -monitor unix:/tmp/mon.sock,server,nowait &
Q=$!
sleep $S
printf 'screendump %s.ppm\n' $P | python3 -c "
import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect('/tmp/mon.sock'); time.sleep(.5); s.send(sys.stdin.read().encode()); time.sleep(1.5)"
kill $Q 2>/dev/null; wait $Q 2>/dev/null
ls -la $P.serial $P.ppm 2>&1
