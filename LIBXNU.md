# libxnu

A fork of [AFK-surf/xnulinux](https://github.com/AFK-surf/xnulinux) that aims to cover every published XNU
(10.0 to current), and to run on x86_64 as well as arm64. Early stage; see the roadmap.

No Apple source is stored here. `scripts/libxnu-fetch.sh` fetches pinned tags from
`apple-oss-distributions/xnu` into `src/` (git-ignored). You build each version yourself.

```bash
scripts/libxnu-fetch.sh --list 10.6     # tags matching a manifest entry
scripts/libxnu-fetch.sh 10.6            # fetch newest tag for that entry
scripts/libxnu-fetch.sh xnu-1456.1.26   # or an exact tag
```

`versions/manifest.tsv` maps macOS versions to XNU tag prefixes. Every prefix resolves to at least one tag, but the
macOS-to-XNU mapping is from memory and still needs checking against Apple's release tables.

## Roadmap
1. [x] Fork, manifest, fetch script.
2. [~] Containerised build toolchain. `docker/Dockerfile.toolchain` builds an osxcross image (clang, cctools-port, macOS SDK);
   `libxnu-toolchain:10.13` builds and emits Mach-O i386 and x86_64 objects. Still missing for a full XNU build: MIG,
   ctfconvert/ctfmerge, kextsymboltool and the per-version patches. Nothing from XNU has been compiled yet.
3. [ ] Boot built kernels under QEMU/KVM to verify them.
4. [ ] Research spike: hosting XNU as a module in x86_64 Linux (go/no-go decision after).

Upstream xnulinux docs and scripts are unchanged and remain arm64-only. Add upstream with
`git remote add upstream https://github.com/AFK-surf/xnulinux.git` to keep merging.
