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
3. [~] Boot built kernels under QEMU. **The 10.6 kernel boots to "Still waiting for root device"** (the expected stop without a root filesystem).
   - Chameleon (boot-132 based BIOS bootloader, `ldx/chameleon`) builds with `docker/patch-ld64.sh` +
     `scripts/build-chameleon.sh`. ld64 had to be patched for 16-bit scattered relocations; Apple's ld-classic was not used
     (it needs Darling and a 565 MB Apple download, and shares ld64's relocation check).
   - `scripts/mk-boot-disk.sh` builds a FAT32 disk without mounting (no HFS+ or loop support in Docker's kernel):
     MBR boot0, boot1f32, `/boot`, `/mach_kernel`. `scripts/qemu-boot.sh`, `qemu-mon.py`, `qemu-type.py` drive QEMU.
   - Result (QEMU TCG, q35, Penryn): Chameleon loads the 5.2 MB kernel from FAT32, then it prints
     `Darwin Kernel Version 10.8.0 ... root:xnu-1504.15.3/obj/RELEASE_X86_64`, sets up VM (`vm_page_bootstrap`, kext
     submap) and prints `mig_table_max_displ = 73`.
   - The first halt was a panic, read from the guest with `pmemsave` of `debug_buf` (the console shows nothing):
     `Unable to find driver for this platform: "ACPI"` (`IOPlatformExpert.cpp:1385`). Apple's platform drivers
     (AppleACPIPlatform etc.) are closed-source kexts, absent from the open source drop, so IOKit falls through to
     `IOPanicPlatform`. `patches/xnu-1504/0002` makes that fallback start the generic `IOPlatformExpert` instead.
   - The next stall (CPU idle in `machine_idle`, no output) was found with printf breadcrumbs
     (`patches/xnu-1504/0003-boot-trace-printfs.patch`, optional, `TRACE=1 scripts/libxnu-patch.sh`): it is
     `ml_get_max_cpus()` inside `commpage_populate()`. That call sleeps until a platform driver reports the CPU count
     with `ml_init_max_cpus()`; the fallback now calls `ml_init_max_cpus(1)` (also in 0002).
   - Result: the 10.6 kernel runs through `bsd_init` (BSD copyright, MAC Framework, buffer headers) and stops where it
     should without a root filesystem: `Waiting on <dict ... IOMedia ... Apple_HFS>` and `Still waiting for root device`.
   - `serial=3` looked like a stall but was lost output: `switch_to_serial_console()` was called, yet `serial_init()` only
     ran for `debug=DB_KPRT`, so the UART stayed uninitialised and `uart_putc` dropped every byte (the screen stops
     updating too). `patches/xnu-1504/0004` calls `serial_init()` when `serial&1`. The full kernel log now arrives on COM1.
   - Apply patches with `scripts/libxnu-patch.sh src/xnu-1504.15.3` (verified on a pristine tag).
   - KVM resets were Chameleon's AMD branch: on an AMD host it reads MSR `0xC0010071` (`K10_COFVID_STATUS`), KVM injects
     #GP before any IDT exists, and the guest triple-faults. `-cpu Penryn,+sse4.1,vendor=GenuineIntel` makes Chameleon
     take its Intel path, so no host change (`ignore_msrs`) is needed. `scripts/qemu-kvm-test.sh` boots a disk under KVM
     and logs COM1; the kernel reaches "Waiting on ... Apple_HFS" in under a minute instead of many.
   - Chameleon patches (`patches/chameleon/`, applied by `scripts/build-chameleon.sh`): no `pause()` on a missing SMBIOS
     table (it swallowed keystrokes meant for `boot:`), and the OS version is read from FAT32 volumes too.
   - Chameleon picks the `boot_args` layout from `/System/Library/CoreServices/SystemVersion.plist`, normally on HFS+.
     Without it every kernel gets the pre-10.7 layout, and a 10.7+ kernel panics with `Invalid memory map descriptor
     size`. `mk-boot-disk.sh KERNEL OUT FLAGS 10.7` writes a stub plist (text only, no Apple content).
   - `scripts/qemu-panic-dump.sh` pauses on the guest's triple fault and prints the kernel panic log from `debug_buf`.
   - **10.7 (xnu-1699.32.7) builds and boots the same way**: Darwin 11.4.2, generic platform expert, `Waiting on ...
     Apple_HFS`. `patches/xnu-1699/` holds 0001 (build fixes: prebuilt SETUP tools via `scripts/build-xnu-old.sh`,
     no `-Werror`/`-freorder-blocks`, `-std=gnu++98`, AES `movzx` sizes, `cmpq`, `__cxa_atexit`, gawk escape, kxld
     attribute comma), plus 0002 and 0004 shared with 1504. Build with `scripts/docker-build-old.sh src/xnu-1699.32.7`
     (installs the tool shims in the container first; set `HOST_CC=gcc` etc. because `xcrun -find cc` is the cross compiler).
   - **10.8 (xnu-2050.48.11) builds and boots too** (Darwin 12.5.0, same root-device wait). `patches/xnu-2050/0001` is
     the 10.7 set re-cut for this tree plus: `compute_pageout_gc_throttle(void *)` prototype, `aligned(64)` in `gdt.c`
     (`CPU_CACHE_SIZE` not visible), `movw` for segment-register moves in `idt64.s`; the build also needs
     `SHELL=/bin/bash` (the `$[ ]` arithmetic that places `__HIB` is not dash-compatible), which `docker-build-old.sh`
     now passes. `scripts/build-xnu-old.sh` links `decomment` and `md` for 10.8's SETUP.
   - **10.9 (xnu-2422.115.4) builds and boots** (Darwin 13.4.0, same root-device wait). `patches/xnu-2422/0001` is the
     10.8 set re-cut, plus a stand-in pthread function table in `bsd/kern/pthread_shims.c`: 10.9 moved pthread/psynch
     into `pthread.kext` (a separate Apple project, not in the xnu tree) and panics at `bsd_init` without it. The stub
     only makes the boot-time hooks no-ops; its syscall entries are NULL, so it is for bring-up only.
   - **10.10 (xnu-2782.40.9) builds and boots** (Darwin 14.5.0, same root-device wait). `patches/xnu-2782` is the 10.9 set
     re-cut (the `0002`/`0004` boot patches apply unchanged), plus: `makekdebugevents.py` ported to Python 3, a
     `replacecontents` shim in `build-xnu-old.sh` (new SETUP tool), `PYTHON=true` and `-k` in `docker-build-old.sh` (the
     lldbmacros install step needs Python 2), and `-output` of the kextsymboltool export check pointed at a file instead of
     `/dev/null` (Linux `lseek` on `/dev/null` always returns 0, which that tool treats as a write error). 10.10 names the
     kernel `kernel`, not `mach_kernel`, and Chameleon looks for it at `/System/Library/Kernels/kernel`, which
     `mk-boot-disk.sh` now also fills. SHA-1, MD5 and SHA-2 normally come from `corecrypto.kext`, not in the xnu tree: the
     first `mptcp_init` panicked in `SHA1Init` through a NULL function table. `libkern/crypto/corecrypto_{sha1,md5,sha2}.c`
     are replaced by small standalone implementations (checked against `hashlib` on edge lengths); AES, DES and HMAC still
     need the kext and stay unavailable.
   - **10.11 (xnu-3248.60.10) builds and boots** (Darwin 15.6.0, same root-device wait). `patches/xnu-3248` is the 10.10
     set re-cut (one hunk each in `SETUP/Makefile`, `makesyscalls.sh`, `MakeInc.def` and the SHA-2 file needed redoing), plus:
     `waitq.c` no longer takes `typeof` of a bit-field; `-I$(SRCROOT)/libkern` as a last-resort include path (`bsd` includes
     `<libkern/section_keywords.h>`, which no header-export list installs); `libkern/gen/libxnu_rt.c` stubs the two LLVM
     PGO buffer helpers that `OSKext.cpp` links against; and `i386_vm_init.c` falls back to the memory-map size when
     `boot_args.PhysicalMemorySize` is 0, which Chameleon never fills (otherwise `zone_init` panics). `tcp_init` needs AES,
     so `corecrypto_aes.c` now has a standalone AES key schedule/ECB/CBC (checked against OpenSSL for 128/192/256 bit), and
     `g_crypto_funcs` starts as an all-NULL table instead of NULL. AES-GCM and AES-XTS remain unavailable.
     `docker/build-setup-tools.sh` defines the empty `__WATCHOS_PROHIBITED`-style availability macros the tree's headers use.
   - **10.12 (xnu-3789.70.16) builds and boots** (Darwin 16.7.0, same root-device wait). `patches/xnu-3789` is the 10.11
     set re-cut (several hunks were already fixed upstream; `-Weverything -Werror` is now `-w`). New in 10.12: the kernel
     logs through libdispatch's firehose, whose header (`os/firehose_buffer_private.h`) and `libfirehose_kernel` are not in
     the xnu tree. `libkern/os/firehose_buffer_private.h` declares the handful of entry points xnu calls and
     `libkern/gen/libxnu_rt.c` stubs them (buffer reservations fail, so `os_log` uses the static boot chunk); the link no
     longer asks for `-lfirehose_kernel`. The host-built SETUP tools need more empty `sys/_types/*` shims
     (`tools-src/shim`). Expect a 30 second pause before the root wait line: `IOFindBSDRoot` first waits for any
     `IOBSD` resource and prints `!BSD` when none appears, so give `qemu-kvm-test.sh` `WAIT=100`.
   - **10.13 (xnu-4570.71.2) builds and boots** (Darwin 17.7.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-4570` is the 10.12 set re-cut: warning flags now come from `USE_WERROR := 0` and `-w`, `g_crypto_funcs`
     is `SECURITY_READ_ONLY_LATE` but still starts as the all-NULL table, `serial_init()` moves to the new
     `SERIALMODE_OUTPUT` branch, `pthread_shims.c` drops two table fields this release removed, `if_ipsec.c` guards a
     field that only exists with `IPSEC_NEXUS`, and `vm_object.c` copies the template with `memcpy` (the struct has a
     `const` member that clang refuses to assign). `lck_rw_t` is a `#pragma pack(1)` union, so clang calls
     `__atomic_load_4` and friends instead of inlining them; `libxnu_rt.c` provides those libatomic entry points
     (1/2/4/8 bytes) from `__sync` builtins.
   - **10.14 (xnu-4903.270.47) builds and boots** (Darwin 18.7.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-4903` is the 10.13 set re-cut by hand (Apple reformatted much of the tree, so most hunks no longer
     applied). New in 10.14: `pthread_shims.c` moved to `bsd/pthread/` (the do-nothing table is re-added there);
     `is_xeon_sp()` in `cpuid.h` uses `cfgAdr`/`cfgDat`/`XeonCapID5`, which no header of the open source drop defines, so
     they are defined next to it; `subr_log.c` needs libdispatch's firehose default sizes (the stand-in header grew
     them); a `const` count made clang treat an array in `mach_kernelrpc.c` as a VLA that a `goto` jumps over. The kernel
     PRNG is now registered by `corecrypto.kext` through `register_and_init_prng()`; without it the first `random()`
     used a NULL mutex. `libxnu_prng_register()` (in `libkern/gen/libxnu_rt.c`, called from `kernel_bootstrap_thread`
     before `PE_init_iokit`) registers a small SHA-256 hash generator. It is for bring-up and has not been reviewed for
     cryptographic strength: do not rely on it for anything that needs real randomness.
   - **10.15 (xnu-6153.141.1) builds and boots** (Darwin 19.6.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-6153` is the 10.14 set re-cut. **DriverKit support is stripped out:** its kernel headers
     (`DriverKit/*.h`) and `*.iig.cpp` are generated from `.iig` files by Apple's closed `iig` tool. `iokit/DriverKit`
     writes empty stub headers, the `.iig.cpp` files and `IOUserServer.cpp` are dropped from `iokit/conf/files`, the
     `_Methods` dispatch macros in `OSMetaClass.h` are empty, and `iokit/Kernel/libxnu_driverkit.cpp` supplies
     `IOUserServer` and friends as no-ops that report "unsupported" (user-space drivers (dexts) cannot load). Other
     changes: `bsd/sys/Makefile` copies `_posix_availability.h` and `_symbol_aliasing.h` from the SDK (the generators
     need bash and `availability.pl`); `-ftrivial-auto-var-init` flags are dropped; `nfs_node.c` was missing a `ctx`
     declaration; the PRNG registration changed to `register_and_init_prng(ctx, funcs)` with per-CPU generators, so the
     bring-up generator was adapted (same caveat: not for real randomness); `cc_rand_generate()` (used by
     `necp_init`) needs a `ccrng` entry in the crypto table, which now returns `read_random()`.
   - **11 (xnu-7195.141.2) builds and boots** (Darwin 20.6.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-7195` is the 10.15 set re-cut, with the same DriverKit stand-ins (plus `IOUserServerCheckInToken` and a
     few new `IOUserServer` members). Pass **`10.15`, not `11`,** as the OS version to `mk-boot-disk.sh`: Chameleon
     only picks the modern boot_args layout for a `10.x` plist, and with `11` the kernel gets an old-layout structure
     (`ksize` 0, no device tree) and zeroes its own memory in `Idle_PTs_init`. Other changes: the kernel does not run
     `generate_symbolset_plist.sh`'s `plutil` (`PLUTIL = true`); the host SETUP tools get a `mach/vm_page_size.h` shim
     (`tools-src/shim/mach/`); `MAP_32BIT` is defined unconditionally; `ml_init_max_cpus()` is now `ml_set_max_cpus()`;
     Chameleon provides no EFI/ACPI tables, so the firmware CPU count (0) falls back to 1; the DeviceTree is
     bounds-checked now, so an empty tree is used when the bootloader passes none; and the PRNG function table has a
     new `init_with_getentropy` entry (same bring-up caveat as before).
   - **12 (xnu-8020.140.41) builds and boots** (Darwin 21.6.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-8020` is the 11 set re-cut (pass `10.15` to `mk-boot-disk.sh`, as for 11). New in 12: the typed
     allocator needs Apple-clang builtins (`__builtin_xnu_type_signature/summary/types_compatible`), stood in by macros
     in `kalloc.h` (no type bucketing); `kalloc_type_view_parse()` panics for `KCFormatDynamic`, so `kcformat.c`
     reports the single-image kernel as `KCFormatStatic`; `uio_stackbuf_t` is a plain `char` (clang rejects arrays of
     the over-aligned 1-byte type); `__firehose_merge_updates` returns `bool`. **`-ftrivial-auto-var-init=zero` is back
     on**: `bsd_init()` reads an uninitialised `policy_check_flags` when no boot-arg is given, and Apple's build zeroes
     it (the second, removed-from-clang flag stays out). The DriverKit stand-ins grew `IOUserServerCheckInToken`'s new
     API and a minimal, real `IOSystemStateNotification` service: `IOService::setPlatform()` dereferences it
     unconditionally, so a NULL stand-in gets turned into a trap by the optimiser. `__kernel_ptr_semantics` is
     defined empty for the host SETUP tools.
   - **13 (xnu-8792.81.2) builds and boots** (Darwin 22.6.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-8792` is the 12 set re-cut (pass `10.15` to `mk-boot-disk.sh`). New in 13: `IOUserServer` derives from
     `IOUserClient2022`, so the DriverKit stand-ins follow the new signatures; `IODMACommand::free()` called a
     DriverKit-generated `CompleteDMA()` (dext-owned commands cannot exist here, so it is dropped); the trust cache
     runtime needs the Image4 interface that `AppleImage4.kext` registers, so `trust_cache_runtime_init()` logs and
     leaves the runtime NULL instead of panicking (`load_static_trust_cache()` already returns for a NULL runtime).
   - **14 (xnu-10002.81.5) builds and boots** (Darwin 23.3.0, same root-device wait after the 30 second `!BSD` pause).
     `patches/xnu-10002` is the 13 set re-cut (pass `10.15` to `mk-boot-disk.sh`). New in 14:
     - `libxnu-fetch.sh` copies `EXTERNAL_HEADERS/TrustCache` from the 13 source drop: 14 includes it but no longer
       ships it. `build-xnu-old.sh` passes `RC_DARWIN_KERNEL_VERSION` (the SDK has no `System.kext`) and
       `DO_CTFMERGE=0`. The host SETUP tools get `tools-src/shim/libxnu_cdefs.h` for xnu's enum macros.
     - The typed-allocator stand-ins need care here: an all-zero type summary reads as "data-only" and "pointer array",
       which leaves no variable-size views and crashes `kalloc_init()`, so neither flag is derived from it, and two
       zone-budget divisions are guarded against zero.
     - `kmem` guard randomness goes through the crypto table (`random_generate`/`uniform`/`kmem_*`); the stand-ins draw
       from the kernel PRNG. `IOExtensiblePaniclog` (DriverKit-only) is left out of the build.
   - Per-version tooling now lives in the build: `build-xnu-old.sh` builds the tree's own `config`, `setsegname` and
     `kextsymboltool` (`docker/build-config.sh`, `docker/build-setup-tools.sh`; their output and command lines change
     between versions, e.g. `platforms.h` and `setsegname -n`), and the shims grew `installfile`/`install` (BSD flags),
     `gm4`, `ctf_insert`, `codesign_allocate`, `xcrun -show-sdk-*`, and `sysctl hw.physicalcpu/hw.memsize`.
     Clear a tree's `obj/` when switching `config`: make does not re-run it.
   - **10.5 (xnu-1228.15.4): builds as an i386 kernel and boots to root wait.** `scripts/docker-build-old.sh src/xnu-1228.15.4 I386`
     gives a 4.8 MB `mach_kernel`. 10.5 has no SETUP/ tools and hard-codes `/usr/bin/*` tools, so `patches/xnu-1228/0001`
     routes the toolchain through the xcrun shim and sets the install arch to I386 (default was PPC). Other fixes:
     no `-fapple-kext` (clang rejects it for C++ on i386), `-fcommon`, `-fno-stack-protector`, `.space` for `.set ., .+N`,
     branch-hint suffixes (`jnz,pn`) removed, `fake_descriptor.offset` no longer a `:32` bitfield, flexible-array and
     lvalue-cast fixes, and `libkern/gen/libxnu_rt.c` (64-bit division helpers, `atexit`, `__bzero`,
     `mach_msg_destroy_from_kernel`). `tools-src/libkld-stub.c` replaces Apple's libkld (source not published): kexts
     cannot be loaded from memory. A MIG filter drops writes to `pad_end` (absent in 10.5's descriptors).
     Boot fixes shared with 10.4 (all in `0001`): `-fno-zero-initialized-in-bss` (start.s stores `first_avail` before
     `i386_macho_zerofill()` runs, and clang puts `= 0` variables in the zero-filled section, so it was wiped and
     `io_map` mapped video memory over the kernel text); `.align 12` before `hi_remap_text` in `idt.s` (the high-memory
     trampolines are mapped from a page boundary, so every vector ran another vector's stub); and
     `APPLE_KEXT_LEGACY_ABI 0` in `OSMetaClass.h` (clang's pointer-to-member layout is Itanium, not gcc 2.95).
     Boot with `arch=i386 -legacy` (the only combination tested) and the 10.x `SystemVersion.plist` stub; it ends at "Waiting on <IOMedia Apple_HFS>".
   - **10.4 (xnu-792.25.20): builds as an i386 kernel and boots to root wait.** `scripts/docker-build-old.sh src/xnu-792.25.20 I386`
     gives a 4.2 MB `mach_kernel`. It needs the same fixes as 10.5 (`patches/xnu-792/0001`), plus: the source drop lacks
     closing `#endif`s in several headers and `bsd/netat/aurp_*.c`, `TARGET_OS_MAC` hides zlib's `Byte` typedef, a missing
     `sofreelastref` prototype, and GCC lvalue casts (`++((T *)p)`, `*((T *)p)++ = x`, `(T *)p += n`), which
     `tools-src/fix-lvalue-casts.py` rewrites. The boot fixes are the three listed under 10.5.
   - **10.3 (xnu-517.12.7, Darwin 7): builds as an i386 kernel and boots to root wait.** Apple never
     shipped Panther on Intel Macs, but Darwin 7 had an x86 build and its source has `osfmk/i386`. `scripts/docker-build-old.sh
     src/xnu-517.12.7 I386` gives a 3.4 MB `mach_kernel` (`patches/xnu-517/0001`): the 10.4 fixes plus
     `tools-src/fix-i386-asm.py` (gas operand-size inference: `movb ..,%eax`, `movl ..,%cx`), member-function-pointer casts
     through `libxnu_ptmf_cast` (clang rejects them; `IOWorkLoop::_maintRequest` is virtual, so the helper walks the vtable),
     block-scope `static` prototypes, a `-lcc_kext` replacement (`libxnu_rt.c`, plus `strnlen`), and zeroing of stolen
     boot memory. The kernel takes the original `KernelBootArgs_t`, not `boot_args`, so `patches/chameleon/0003` builds one
     (its layout is generated from your own xnu-517 tree by `scripts/build-chameleon.sh`, nothing from Apple is committed).
     With that the kernel gets through early init into `bsd_init`, but then idled in `hlt`: Panther's PIC and clock interrupts
     come from a platform driver the open source drop lacks. `patches/xnu-517/0003` programs the 8259s (vectors 0x20-0x2f,
     only IRQ0 unmasked) in `PE_init_platform` and, while no platform driver has installed a handler, routes IRQ0 to
     `hardclock()` in `PE_incoming_interrupt`. The kernel then reaches "Waiting on <IOMedia ...>". The console only
     shows the log in text mode; read the message buffer (`msgbuf`) from guest memory when the screen stays dark.
4. [ ] Research spike: hosting XNU as a module in x86_64 Linux (go/no-go decision after).

Upstream xnulinux docs and scripts are unchanged and remain arm64-only. Add upstream with
`git remote add upstream https://github.com/AFK-surf/xnulinux.git` to keep merging.
