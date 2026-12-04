#!/bin/bash
# Run INSIDE libxnu-boot (docker run --device /dev/kvm): boot a disk, pause on the guest's reset (triple fault) and
# dump the kernel's panic log. usage: qemu-panic-dump.sh DISK.img DEBUG_BUF_PHYS [FLAGS]   (phys = nm _debug_buf - 0xffffff8000000000)
D=$1; B=$2; F=${3:--v serial=3 arch=x86_64}
rm -f /tmp/mon.sock /work/out/dbuf.bin
qemu-system-x86_64 -enable-kvm -no-reboot -action shutdown=pause -cpu Penryn,+sse4.1,vendor=GenuineIntel -machine q35 -m 2048 -smp 1 \
  -drive file="$D",format=raw,if=ide -vga std -display none -monitor unix:/tmp/mon.sock,server,nowait &
sleep 12; python3 /work/scripts/qemu-type.py /tmp/mon.sock "$F"; sleep 8
python3 /work/scripts/qemu-mon.py /tmp/mon.sock "pmemsave $B 4096 \"/work/out/dbuf.bin\"" >/dev/null 2>&1
kill %1; tr -c "[:print:]\n" "\n" < /work/out/dbuf.bin | grep -a "..."  | head -${LINES_MAX:-30}
