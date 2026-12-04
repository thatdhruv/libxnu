#!/bin/bash
# Run INSIDE libxnu-toolchain: patch cctools-port's ld64 to accept 16-bit absolute scattered relocations
# (real-mode code in boot loaders, e.g. Chameleon's libsaio/asm.s) and install it as the i386/x86_64 Darwin linker.
set -euo pipefail
D=/opt/osxcross/build/cctools-port/cctools/ld64/src
python3 - "$D/ld/parsers/macho_relocatable_file.cpp" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
a="""					if ( sreloc->r_length() != 2 )
						throwf("unsupported r_length=%d for scattered vanilla reloc", sreloc->r_length());"""
b="""					if ( sreloc->r_length() == 1 ) {
						// libxnu: 16-bit absolute scattered reloc
						contentValue = LittleEndian::get16(*((uint16_t*)fixUpPtr));
						target.addend = (int32_t)contentValue - (int32_t)(target.atom->objectAddress());
						parser.addFixups(src, ld::Fixup::kindStoreLittleEndian16, target);
						break;
					}
"""+a
if b in s: sys.exit(0)
assert a in s; open(p,'w').write(s.replace(a,b,1))
PY
make -C "$D" -j"$(nproc)" >/dev/null 2>&1
cp "$D/ld/.libs/ld" /opt/osxcross/target/bin/i386-apple-darwin17-ld
echo "ld64 patched and installed"
