#!/bin/bash
# Run INSIDE libxnu-toolchain (after docker/setup-old-tools.sh, plus: apt-get install nasm xxd libncurses-dev).
# Builds Chameleon (boot-132 based Darwin BIOS bootloader, from boot-src/chameleon) as far as it currently goes.
# Prerequisites in the container: docker/setup-old-tools.sh, docker/patch-ld64.sh (modern ld64 rejects Chameleon's 16-bit
# real-mode relocations), and apt packages nasm xxd bc libncurses-dev.
# Output: sym/i386/{boot0,boot1f32,boot} under /tmp/cham (copy them to out/chameleon/ for scripts/mk-boot-disk.sh).
set -euo pipefail
SRC=${1:-/work/boot-src/chameleon}; W=/tmp/cham
rm -rf $W && cp -r "$SRC" $W && cd $W
for p in /work/patches/chameleon/*.patch; do patch -p1 < "$p"; done
# natively built kconfig front end, run non-interactively in "rebuild" mode to generate auto.conf/autoconf.h/autoconf.inc
cd i386/config && gcc -w -DKBUILD_NO_NLS "-DCURSES_LOC=<ncurses.h>" -DPATH_MAX=256 '-DPACKAGE="chameleon"' -I. \
  cconfig.c zconf.tab.c yesno.c textbox.c menubox.c checklist.c inputbox.c -o /usr/local/bin/cconfig -lncurses -lmenu && cd $W
echo 1 > revision; : > .config
cconfig Cconfig rebuild >/dev/null 2>&1
sed -i '/_MODULE=/d; s/^CONFIG_MODULES=y/# CONFIG_MODULES is not set/' .config   # no loadable modules for the first build
cconfig Cconfig rebuild >/dev/null 2>&1
make vers.h CC=cc >/dev/null 2>&1 || true
mkdir -p sym/i386 obj/i386/boot2
printf '// stub: no built-in modules\n#include <modules.h>\nvoid start_built_in_modules() {}\n' > sym/i386/boot_modules.c
printf 'void start_built_in_modules(); \n' > sym/i386/boot_modules.h
# Chameleon calls ar/ranlib by bare name: they must be the Darwin ones (Mach-O archive tables)
ln -sf "$(command -v x86_64-apple-darwin17-ar)" /usr/local/bin/ar; ln -sf "$(command -v x86_64-apple-darwin17-ranlib)" /usr/local/bin/ranlib
# libgcc's 64-bit division helpers are not available for i386 Darwin: add ours to libklibc.a
for d in klibc libsa libsaio; do make -C i386/$d CC="/usr/bin/xcrun cc -fcommon" LD=x86_64-apple-darwin17-ld 2>&1 | tail -1 || true; done
/usr/bin/xcrun cc -fcommon -arch i386 -Os -fno-builtin -fno-stack-protector -c /work/scripts/chameleon-rt.c -o obj/i386/chameleon-rt.o
ar r sym/i386/libklibc.a obj/i386/chameleon-rt.o && ranlib sym/i386/libklibc.a
# host tools used by boot2's Makefile: segsize and machOconv, built natively for Linux
for t in segsize machOconv; do gcc -w -I/work/scripts/chameleon-shim -I/opt/osxcross/build/cctools-port/cctools/include -idirafter /opt/osxcross/build/cctools-port/cctools/include/foreign -D__LITTLE_ENDIAN__ i386/util/$t.c -o sym/i386/$t; done
for d in boot0 boot1 boot2; do
  echo "== $d"; make -C i386/$d SHELL=/bin/bash CC="/usr/bin/xcrun cc -fcommon" LD=x86_64-apple-darwin17-ld 2>&1 | grep -v '^\s*\[CC' | tail -8 || true
done
ls -la sym/i386
