#!/bin/bash
# Run INSIDE libxnu-toolchain: build an old (10.6-era) XNU tree. Usage: build-xnu-old.sh SRC_DIR ARCH KERNEL_CONFIG
set -x
SRC=$(realpath "$1"); ARCH=${2:-X86_64}; KC=${3:-RELEASE}; NAME=$(basename "$SRC")
export SRCROOT=$SRC OBJROOT=/work/out/$NAME/obj DSTROOT=/work/out/$NAME/dst SYMROOT=/work/out/$NAME/sym
mkdir -p "$OBJROOT" "$DSTROOT" "$SYMROOT"
SDK=${SDKROOT:-/opt/osxcross/target/SDK/MacOSX10.13.sdk}
cd "$SRC" && make ARCH_CONFIGS="$ARCH" KERNEL_CONFIGS="$KC" SDKROOT="$SDK" "${@:4}"
