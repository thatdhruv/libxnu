#!/bin/bash
# Run INSIDE libxnu-boot: boot a disk under TCG with QEMU's exception log (out/tcg.log) and print the first fault.
# usage: qemu-tcg-trace.sh DISK.img [FLAGS]    (slow: Chameleon takes ~45 s to reach its prompt)
D=$1; F=${2:--v serial=3 arch=x86_64}
cd /work; rm -f /tmp/mon.sock out/tcg.log
qemu-system-x86_64 -accel tcg -no-reboot -d int,cpu_reset -D out/tcg.log -cpu Penryn -machine q35 -m 2048 -smp 1 \
  -drive file="$D",format=raw,if=ide -vga std -display none -serial file:out/tcg.serial -monitor unix:/tmp/mon.sock,server,nowait &
sleep 45; python3 scripts/qemu-type.py /tmp/mon.sock "$F"; sleep 60; kill %1
grep -m6 -n "^ *[0-9]*: v=" out/tcg.log | cut -c1-200
