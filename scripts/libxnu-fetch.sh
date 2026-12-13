#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Fetch a pinned XNU source tree from Apple's open source mirror. Nothing from Apple is committed to this repo.
# Usage: libxnu-fetch.sh ID|TAG        fetch into src/<tag>
#        libxnu-fetch.sh --list [ID]   show matching tags (all tags if no ID)
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=${XNU_REPO:-https://github.com/apple-oss-distributions/xnu.git}
tags() { git ls-remote --tags "$REPO" | awk '{print $2}' | sed 's#refs/tags/##' | grep -v '\^{}' | sort -V; }
prefix_of() { awk -F'\t' -v id="$1" '$1==id {print $3}' versions/manifest.tsv; }
if [ "${1:-}" = --list ]; then
  if [ -n "${2:-}" ]; then p=$(prefix_of "$2"); [ -n "$p" ] || { echo "unknown id $2" >&2; exit 1; }; tags | grep -F "$p"
  else tags; fi
  exit 0
fi
[ $# -eq 1 ] || { sed -n 3,6p "$0" >&2; exit 2; }
arg=$1; p=$(prefix_of "$arg")
if [ -n "$p" ]; then tag=$(tags | grep -F "$p" | tail -1); else tag=$arg; fi
[ -n "$tag" ] || { echo "no tag matches $arg" >&2; exit 1; }
dest=src/$tag
if [ -d "$dest/.git" ]; then echo "$dest already fetched"; exit 0; fi
git clone --depth 1 --branch "$tag" "$REPO" "$dest"
echo "$tag" "$(git -C "$dest" rev-parse HEAD)" >> src/FETCHED.txt
# 10002 (14) still includes <TrustCache/API.h> but no longer ships it: take Apple's copy from the 13 source drop
case $tag in xnu-10002.*)
  tmp=$(mktemp -d)
  git clone -q --depth 1 --branch xnu-8792.81.2 --filter=blob:none --sparse "$REPO" "$tmp"
  git -C "$tmp" sparse-checkout set EXTERNAL_HEADERS/TrustCache
  cp -R "$tmp/EXTERNAL_HEADERS/TrustCache" "$dest/EXTERNAL_HEADERS/"
  rm -rf "$tmp" ;;
esac
echo "fetched $tag -> $dest"
