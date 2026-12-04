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
   - `xnu-1504.15.3` (10.6) x86_64 RELEASE: **builds and links** a Mach-O x86_64 `mach_kernel` (5.2 MB, `_i386_init` present).
     It has not been booted yet (step 3), so treat it as unverified. `patches/xnu-1504/0001-modern-clang-build-fixes.patch`
     is needed (27 files). Main changes: DTrace disabled, `ntohs` via `__builtin_bswap16`, old assembler directives
     (`.set ., .+N` to `.space`, explicit suffixes), PPC headers guarded, VLA-in-struct fixes, a missing
     `CPUFAMILY_INTEL_SANDYBRIDGE`, a `mach_msg_destroy_from_kernel` stub (newer MIG emits it), a `__cxa_atexit` stub and a
     `___bzero` alias (modern clang). The compiler shim adds `-fgnu89-inline -mmacosx-version-min=10.6 -Wno-error`.
     CTF tools are stubs, so there is no CTF data. The makefiles hide failures behind exit 0: check the log for `error:`.
3. [ ] Boot built kernels under QEMU/KVM to verify them. Not done. Findings so far: Docker has `/dev/kvm`, and QEMU, OVMF and
   `hfsprogs` are installable in an Ubuntu 24.04 image. QEMU cannot load XNU directly (`-kernel` is Linux/multiboot only), so a
   Darwin bootloader and an HFS+ volume are needed. Chosen route: Chameleon (boot-132 based, BIOS, source at ldx/chameleon,
   GPLv2/APSL) built with this toolchain. Its build is Darwin-flavoured: kconfig `cconfig`, `cc -arch i386`, `ld -preload`, nasm;
   `make config` is interactive, so `auto.conf` and `autoconf.h` must be written by hand. Success for a first milestone is
   `scripts/build-chameleon.sh` (run in the container) now builds boot0, boot1h and the libraries; `boot2` fails at link
   because modern ld64 rejects the 16-bit scattered relocations in `libsaio/asm.s`. Options: Apple's ld-classic (from
   Command Line Tools, as macOS-DroidVM does), patching ld64, or porting boot2 to an ELF link plus a flat-binary step.
   Success for a first milestone is the kernel printing its banner on the serial console (`-v serial=3`) and then waiting for a root device.
4. [ ] Research spike: hosting XNU as a module in x86_64 Linux (go/no-go decision after).

Upstream xnulinux docs and scripts are unchanged and remain arm64-only. Add upstream with
`git remote add upstream https://github.com/AFK-surf/xnulinux.git` to keep merging.
