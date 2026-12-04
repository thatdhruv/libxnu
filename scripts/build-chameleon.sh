#!/bin/bash
# Run INSIDE libxnu-toolchain (after docker/setup-old-tools.sh, plus: apt-get install nasm xxd libncurses-dev).
# Builds Chameleon (boot-132 based Darwin BIOS bootloader, from boot-src/chameleon) as far as it currently goes.
# STATUS: boot0/boot1* (stage 0/1), libklibc, libsa, libsaio build. The final `boot` (boot2) link FAILS:
#   ld: in libsaio.a(asm.o), in section __INIT,__text reloc 0: unsupported r_length=1 for scattered vanilla reloc
# modern ld64 (cctools-port) rejects the 16-bit relocations in the real-mode code. Needs Apple's ld-classic or an ld64 patch.
set -euo pipefail
SRC=${1:-/work/boot-src/chameleon}; W=/tmp/cham
rm -rf $W && cp -r "$SRC" $W && cd $W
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
for d in klibc libsa libsaio boot0 boot1 boot2; do
  echo "== $d"; make -C i386/$d CC="/usr/bin/xcrun cc" LD=x86_64-apple-darwin17-ld 2>&1 | grep -v '^\s*\[CC' | tail -8 || true
done
ls -la sym/i386
