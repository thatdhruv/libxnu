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
2. [~] Containerised build toolchain and a first XNU build.
   - `docker/Dockerfile.toolchain` builds the osxcross image (clang, cctools-port, macOS SDK).
   - `docker/setup-old-tools.sh` (run inside it) builds MIG, kextsymboltool, setsegname and `config`, and installs shims
     for macOS-only tools (xcrun, sysctl, md, decomment, ctf*, vers_string). Apple source for these is fetched, not stored.
   - `scripts/build-xnu-old.sh SRC ARCH CONFIG` runs the old-style XNU makefiles.
   - `xnu-1504.15.3` (10.6) x86_64 RELEASE: configures and compiles ~500 objects. It does NOT link yet. Known open
     errors: `kern_malloc.c` variable-length array in a struct, a duplicate dtrace probe symbol in `kern_exec.c`,
     `CPUFAMILY_INTEL_SANDYBRIDGE` not found in `cpuid.c` (header search order), and ppc headers pulled in by
     `vm_resident.c`. `patches/xnu-1504/` holds the fixes so far. The makefile loop hides failures behind exit 0, so
     check the log for `error:`, not the exit status.
3. [ ] Boot built kernels under QEMU/KVM to verify them.
4. [ ] Research spike: hosting XNU as a module in x86_64 Linux (go/no-go decision after).

Upstream xnulinux docs and scripts are unchanged and remain arm64-only. Add upstream with
`git remote add upstream https://github.com/AFK-surf/xnulinux.git` to keep merging.
