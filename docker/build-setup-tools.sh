#!/bin/bash
# Run INSIDE libxnu-toolchain (after setup-old-tools.sh): build the tree's own SETUP/setsegname and SETUP/kextsymboltool
# (their command lines differ between XNU versions). usage: build-setup-tools.sh SRC_TREE OUT_DIR
set -euo pipefail
X=$1; O=$2; C=/opt/osxcross/build/cctools-port/cctools; I=$C/include
FL=(-w -D__kernel_ptr_semantics= -D__WATCHOS_PROHIBITED= -D__TVOS_PROHIBITED= -D__IOS_PROHIBITED= -D__OSX_PROHIBITED= -D__WATCHOS_UNAVAILABLE= -D__TVOS_UNAVAILABLE= -D_GNU_SOURCE "-Dgetprogname()=program_invocation_short_name" -D__LITTLE_ENDIAN__ "-D__private_extern__=__attribute__((visibility(\"hidden\")))" -I/work/tools-src/shim -include stdint.h -include libxnu_cdefs.h -I$I -idirafter $X/iokit -idirafter $X/osfmk -idirafter $I/foreign)
gcc -O1 "${FL[@]}" $X/SETUP/kextsymboltool/kextsymboltool.c -o $O/kextsymboltool $C/libmacho/.libs/libmacho.a $C/libstuff/.libs/libstuff.a $C/libmacho/.libs/libmacho.a -lstdc++ -luuid
gcc -O1 "${FL[@]}" $X/SETUP/setsegname/setsegname.c -o $O/setsegname $C/libstuff/.libs/libstuff.a -lstdc++ -luuid
