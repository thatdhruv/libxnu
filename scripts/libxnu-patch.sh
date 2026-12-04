#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Apply libxnu's patch series for one XNU tree: libxnu-patch.sh src/xnu-1504.15.3 [patches/xnu-1504]
# Patches whose name contains "trace" are debugging aids (printf breadcrumbs) and are skipped unless TRACE=1.
set -euo pipefail
cd "$(dirname "$0")/.."
tree=$1; dir=${2:-patches/$(basename "$tree" | sed -E 's/^(xnu-[0-9]+)\..*/\1/')}
[ -d "$dir" ] || { echo "no patch directory $dir" >&2; exit 1; }
for p in "$dir"/*.patch; do
  case $p in *trace*) [ "${TRACE:-0}" = 1 ] || { echo "skip $p (TRACE=1 to apply)"; continue; };; esac
  git -C "$tree" apply --check "$(realpath "$p")" && git -C "$tree" apply "$(realpath "$p")" && echo "applied $p"
done
