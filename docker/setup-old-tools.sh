#!/bin/bash
# Run INSIDE libxnu-toolchain: install the macOS-only build tools that old XNU (10.4-10.6 era) makefiles call.
# Builds MIG, kextsymboltool, setsegname and `config` from source; installs shims for xcrun, md, sysctl, decomment, ctf*, vers_string.
# Sources for kextsymboltool/setsegname/config come from xnu-1699.32.7's SETUP/ (absent from xnu-1504's tree); fetched into tools-src/.
set -euo pipefail
T=/work/tools-src; C=/opt/osxcross/build/cctools-port/cctools; I=$C/include; RAW=https://raw.githubusercontent.com/apple-oss-distributions/xnu/xnu-1699.32.7/SETUP
if [ ! -x /usr/local/bin/mig ]; then
  git clone -q https://github.com/markmentovai/bootstrap_cmds.git /opt/bootstrap_cmds && cd /opt/bootstrap_cmds && git checkout -q f337e60074
  autoreconf --install >/dev/null 2>&1 && ./configure --prefix=/usr/local >/dev/null && make -j"$(nproc)" >/dev/null 2>&1 && make install >/dev/null 2>&1
fi
mkdir -p $T/shim $T/config; cd $T
echo '#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <strings.h>
#include <stdint.h>' > shim/libc.h
echo '#include "/usr/include/strings.h"' > shim/strings.h
for f in kextsymboltool setsegname; do [ -f $f.c ] || curl -sfL $RAW/$f/$f.c -o $f.c; done
# XNU headers are only needed as a last-resort include path; the 1504 tree must already be in /work/src
X=$(ls -d /work/src/xnu-1504* | head -1)
FL=(-w -D__LITTLE_ENDIAN__ "-D__private_extern__=__attribute__((visibility(\"hidden\")))" -Ishim -I$I -idirafter $X/iokit -idirafter $X/osfmk -idirafter $I/foreign)
gcc -O1 "${FL[@]}" kextsymboltool.c -o /usr/local/bin/kextsymboltool $C/libmacho/.libs/libmacho.a $C/libstuff/.libs/libstuff.a $C/libmacho/.libs/libmacho.a -lstdc++ -luuid
gcc -O1 "${FL[@]}" setsegname.c -o /usr/local/bin/setsegname $C/libstuff/.libs/libstuff.a -lstdc++ -luuid
cd config
for f in Makefile config.h doconf externs.c lexer.l main.c mkglue.c mkheaders.c mkioconf.c mkmakefile.c mkswapconf.c openp.c parser.y searchp.c; do [ -f $f ] || curl -sfL $RAW/config/$f -o $f; done
rm -rf /tmp/cfg && cp -r . /tmp/cfg && cd /tmp/cfg
sed -i 's|^#include <sys/param.h>|#include <sys/param.h>\n#undef HZ|' config.h
bison -y -d -d -o parser.c parser.y 2>/dev/null; flex --header-file=lexer.yy.h -o lexer.yy.c lexer.l
gcc -w -O0 -I. "-D__unused=__attribute__((unused))" -include stdlib.h -include string.h -include unistd.h -include sys/types.h -include sys/sysmacros.h \
  -o /usr/bin/config externs.c main.c mkglue.c mkheaders.c mkioconf.c mkmakefile.c mkswapconf.c openp.c searchp.c lexer.yy.c parser.c
cd $T/bin
cp xcrun md codesign /usr/bin/; cp installfile /usr/local/bin/; cp installfile /usr/local/bin/install; # BSD install flags (-c -S) are not GNU install flags
 mkdir -p /usr/sbin; cp sysctl /usr/sbin/; cp gm4 ctf_insert codesign_allocate decomment relpath ctfconvert ctfmerge ctfdump vers_string /usr/local/bin/
ln -sf /bin/tar /usr/bin/gnutar
# libkld stand-in (10.4/10.5 libsa links -lkld), fat i386+x86_64
mkdir -p /usr/local/lib; for a in i386 x86_64; do x86_64-apple-darwin17-clang -arch $a -w -c $T/libkld-stub.c -o /tmp/kld.$a.o && x86_64-apple-darwin17-ar rcs /tmp/libkld.$a.a /tmp/kld.$a.o; done
x86_64-apple-darwin17-lipo -create /tmp/libkld.i386.a /tmp/libkld.x86_64.a -output /usr/local/lib/libkld.a
echo "old-xnu tools ready"
