#!/bin/bash
# Run INSIDE libxnu-boot (docker run --device /dev/kvm): boot a disk under KVM, answer Chameleon's prompts,
# log the kernel console from COM1 (needs `serial=3` in FLAGS), screendump at the end.
# usage: qemu-kvm-test.sh DISK.img [FLAGS] [OUTPREFIX]
# vendor=GenuineIntel: Chameleon's AMD branch reads MSR 0xC0010071, which KVM answers with #GP -> triple fault.
D=$1; F=${2:--v serial=3 arch=x86_64}; P=${3:-/work/out/kvm}
rm -f $P.serial $P.ppm /tmp/mon.sock
qemu-system-x86_64 -enable-kvm -cpu Penryn,+sse4.1,vendor=GenuineIntel -machine q35 -m 2048 -smp 1 \
  -drive file="$D",format=raw,if=ide -vga std -display none \
  -serial file:$P.serial -monitor unix:/tmp/mon.sock,server,nowait &
sleep 15
python3 /work/scripts/qemu-type.py /tmp/mon.sock "$F"
for i in 1 2 3; do sleep 4; python3 /work/scripts/qemu-type.py /tmp/mon.sock ""; done   # SMBIOS "press a key"
sleep 40
python3 /work/scripts/qemu-mon.py /tmp/mon.sock "screendump $P.ppm" >/dev/null 2>&1
kill %1
