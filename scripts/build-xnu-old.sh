#!/bin/bash
# Run INSIDE libxnu-toolchain: build an old (10.6-era) XNU tree. Usage: build-xnu-old.sh SRC_DIR ARCH KERNEL_CONFIG
set -x
SRC=$(realpath "$1"); ARCH=${2:-X86_64}; KC=${3:-RELEASE}; NAME=$(basename "$SRC")
export SRCROOT=$SRC OBJROOT=/work/out/$NAME/obj DSTROOT=/work/out/$NAME/dst SYMROOT=/work/out/$NAME/sym
mkdir -p "$OBJROOT" "$DSTROOT" "$SYMROOT"
# 10.7+ trees build config/kextsymboltool/setsegname from SETUP/ (Apple-only headers); use the ones installed by
# docker/setup-old-tools.sh, at the paths MakeInc.cmd and doconf expect.
for t in config:/usr/bin/config kextsymboltool:/usr/local/bin/kextsymboltool setsegname:/usr/local/bin/setsegname decomment:/usr/local/bin/decomment md:/usr/bin/md installfile:/usr/local/bin/installfile; do
  mkdir -p "$OBJROOT/SETUP/${t%%:*}"; ln -sf "${t#*:}" "$OBJROOT/SETUP/${t%%:*}/${t%%:*}"
done
# replacecontents (10.10+): write the arguments to a file only if the contents differ
cat > /usr/local/bin/replacecontents <<'RC'
#!/bin/bash
f=$1; shift; new="$*"
[ -f "$f" ] && [ "$(cat "$f")" = "$new" ] && exit 0
printf '%s\n' "$new" > "$f"
RC
chmod +x /usr/local/bin/replacecontents
mkdir -p "$OBJROOT/SETUP/replacecontents"; ln -sf /usr/local/bin/replacecontents "$OBJROOT/SETUP/replacecontents/replacecontents"
# config differs per version: build the tree's own when it ships one (10.7+), else keep the installed one
[ -d "$SRC/SETUP/config" ] && bash /work/docker/build-config.sh "$SRC" "$OBJROOT/SETUP/config/config.real" && ln -sf config.real "$OBJROOT/SETUP/config/config"
[ -d "$SRC/SETUP/setsegname" ] && for t in kextsymboltool setsegname; do rm -f "$OBJROOT/SETUP/$t/$t"; done && \
  bash /work/docker/build-setup-tools.sh "$SRC" /tmp && for t in kextsymboltool setsegname; do cp /tmp/$t "$OBJROOT/SETUP/$t/$t"; done
SDK=${SDKROOT:-/opt/osxcross/target/SDK/MacOSX10.13.sdk}
# 10002+ trees take the Darwin version from System.kext in the SDK or KDK, which the osxcross SDK does not have
case $NAME in xnu-10002.*) export RC_DARWIN_KERNEL_VERSION=${RC_DARWIN_KERNEL_VERSION:-23.3.0}; set -- "$1" "$ARCH" "$KC" "${@:4}" DO_CTFMERGE=0 ;; esac
cd "$SRC" && make ARCH_CONFIGS="$ARCH" KERNEL_CONFIGS="$KC" SDKROOT="$SDK" "${@:4}"
