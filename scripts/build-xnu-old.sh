#!/bin/bash
# Run INSIDE libxnu-toolchain: build an old (10.6-era) XNU tree. Usage: build-xnu-old.sh SRC_DIR ARCH KERNEL_CONFIG
set -x
SRC=$(realpath "$1"); ARCH=${2:-X86_64}; KC=${3:-RELEASE}; NAME=$(basename "$SRC")
export SRCROOT=$SRC OBJROOT=/work/out/$NAME/obj DSTROOT=/work/out/$NAME/dst SYMROOT=/work/out/$NAME/sym
mkdir -p "$OBJROOT" "$DSTROOT" "$SYMROOT"
# 10.7+ trees build config/kextsymboltool/setsegname from SETUP/ (Apple-only headers); use the ones installed by
# docker/setup-old-tools.sh, at the paths MakeInc.cmd and doconf expect.
for t in config:/usr/bin/config kextsymboltool:/usr/local/bin/kextsymboltool setsegname:/usr/local/bin/setsegname decomment:/usr/local/bin/decomment md:/usr/bin/md; do
  mkdir -p "$OBJROOT/SETUP/${t%%:*}"; ln -sf "${t#*:}" "$OBJROOT/SETUP/${t%%:*}/${t%%:*}"
done
SDK=${SDKROOT:-/opt/osxcross/target/SDK/MacOSX10.13.sdk}
cd "$SRC" && make ARCH_CONFIGS="$ARCH" KERNEL_CONFIGS="$KC" SDKROOT="$SDK" "${@:4}"
