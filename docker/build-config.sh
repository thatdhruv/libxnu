#!/bin/bash
# Run INSIDE libxnu-toolchain: build the tree's own SETUP/config (its output differs per XNU version, e.g. platforms.h in 10.9)
# usage: build-config.sh SRC_TREE OUT_BINARY
set -euo pipefail
S=$1/SETUP/config; rm -rf /tmp/cfgb && cp -r "$S" /tmp/cfgb && cd /tmp/cfgb
sed -i 's|^#include <sys/param.h>|#include <sys/param.h>\n#undef HZ|' config.h
bison -y -d -d -o parser.c parser.y 2>/dev/null; flex --header-file=lexer.yy.h -o lexer.yy.c lexer.l
gcc -w -O0 -I. "-D__unused=__attribute__((unused))" -include stdlib.h -include string.h -include unistd.h -include sys/types.h -include sys/sysmacros.h \
  -o "$2" $(for f in externs main mkglue mkheaders mkioconf mkmakefile mkswapconf openp searchp; do [ -f $f.c ] && echo $f.c; done) lexer.yy.c parser.c
