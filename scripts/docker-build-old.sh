#!/bin/bash
# Run on the host: build an old XNU tree in the toolchain container (tools are installed per container).
# usage: docker-build-old.sh src/xnu-NNNN.x [ARCH] [CONFIG]   -> log in out/<tree>.build.log
cd "$(dirname "$0")/.."
T=$(basename "$1"); A=${2:-X86_64}; C=${3:-RELEASE}
docker run --rm -v "$PWD":/work libxnu-toolchain:10.13 bash -c \
  "bash /work/docker/setup-old-tools.sh >/work/out/$T.setup.log 2>&1; bash /work/scripts/build-xnu-old.sh /work/src/$T $A $C -k SHELL=/bin/bash PLATFORM=MacOSX HOST_CC=gcc HOST_FLEX=flex HOST_BISON=bison HOST_CODESIGN=true PYTHON=true" \
  > out/$T.build.log 2>&1
grep -m5 -n "error:" out/$T.build.log; ls -la out/$T/obj/${C}_$A/mach_kernel out/$T/obj/${C}_$A/kernel 2>&1 | grep -v "No such" | tail -1
