#!/bin/bash
# Run INSIDE libxnu-boot: build a bootable FAT32 disk image (MBR + boot0, FAT32 partition + boot1f32, /boot, /mach_kernel).
# usage: mk-boot-disk.sh KERNEL OUT.img ["KERNEL FLAGS" [OS_VERSION]]
# OS_VERSION (e.g. 10.7): Chameleon picks the boot_args layout from /System/Library/CoreServices/SystemVersion.plist; without
# it every kernel gets the pre-10.7 layout, so 10.7+ kernels panic with "Invalid memory map descriptor size".
set -euo pipefail
K=$1; OUT=$2; FLAGS=${3:--v arch=x86_64}; VER=${4:-}
C=/work/out/chameleon; T=$(mktemp -d)
truncate -s 256M "$OUT"
echo 'start=2048, type=0b, bootable' | sfdisk -q "$OUT"
SECT=$(( ($(stat -c%s "$OUT")/512) - 2048 ))
truncate -s $((SECT*512)) $T/part.img
mkfs.fat -F 32 -n LIBXNU $T/part.img >/dev/null
cat > $T/com.apple.Boot.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Kernel</key><string>mach_kernel</string>
<key>Kernel Flags</key><string>$FLAGS</string>
<key>Timeout</key><string>1</string>
<key>Quiet Boot</key><string>No</string>
</dict></plist>
PL
mcopy -i $T/part.img $C/boot ::boot
mcopy -i $T/part.img "$K" ::mach_kernel
mkdir -p $T/Extra && mcopy -i $T/part.img $T/com.apple.Boot.plist ::com.apple.Boot.plist
if [ -n "$VER" ]; then
  cat > $T/SystemVersion.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>ProductName</key><string>Mac OS X</string>
<key>ProductVersion</key><string>$VER</string>
</dict></plist>
PL
  mmd -i $T/part.img ::System ::System/Library ::System/Library/CoreServices
  mcopy -i $T/part.img $T/SystemVersion.plist ::System/Library/CoreServices/SystemVersion.plist
  # 10.10+: Chameleon looks for the kernel at /System/Library/Kernels/kernel
  mmd -i $T/part.img ::System/Library/Kernels
  mcopy -i $T/part.img "$K" ::System/Library/Kernels/kernel
fi
# boot sector: boot1f32 code with the FAT32 BPB (bytes 3..89) of this filesystem
python3 - "$T/part.img" "$C/boot1f32" <<'PY'
import sys
p=open(sys.argv[1],'r+b'); blob=bytearray(open(sys.argv[2],'rb').read())
bpb=p.read(512); blob[3:90]=bpb[3:90]; p.seek(0); p.write(blob)
PY
dd if=$T/part.img of="$OUT" bs=512 seek=2048 conv=notrunc status=none
dd if=$C/boot0 of="$OUT" bs=446 count=1 conv=notrunc status=none
rm -rf $T; echo "disk ready: $OUT"
