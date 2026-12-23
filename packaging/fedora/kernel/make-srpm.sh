#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds the source RPM of the patched kernel from Fedora's own:
#   Fedora's kernel source RPM for VERSION + the patch series of this repository + a release suffix.
#   ./make-srpm.sh VERSION [RELTAG]          e.g. ./make-srpm.sh 7.3.8-300.fc45 mac1
#   PLAIN=1 ./make-srpm.sh VERSION [RELTAG]  the fixes only (see below)
# Result: rpmbuild/SRPMS/kernel-VERSION-with-.RELTAG.src.rpm in the work directory. No sudo.
#
# The patches are first test-applied on top of Fedora's own patch: if one does not apply, or applies only with
# fuzz, it stops there and nothing is built.
#
# The spec itself selects what is built (a build service cannot pass --with/--without): the base kernel and
# kernel-devel only (no debug variant, tools, selftests, docs; debuginfo is kept, the BTF data needs it).
#
# Two forms:
#   default   the kernel as the author builds and runs it: the series, plus the extras in patches/kernel/VERSION/
#             extras (the BORE scheduler), the config choices in kernel-local (full preemption, BORE), built with
#             Clang + ThinLTO and -march=haswell. This is what the prebuilt packages are.
#   PLAIN=1   Fedora's kernel with the series and nothing else: Fedora's compiler, Fedora's configuration. The
#             source package is produced and its patches verified, but this form has not been built and run by
#             the author since the first kernels of the project.
#
# Patches: patches/kernel/<upstream version> of this repository.
# Work directory: $MAC_LINUX_BUILD/kernel (default ~/mac-linux-build/kernel): the downloaded source package is
# kept in srpm/, the result is in rpmbuild/SRPMS/. Nothing is written inside the repository.
# Exit status: 2 = a patch needs work, 1 = anything else (no signed source package, a missing tool, ...)
set -e
H=$(dirname "$(readlink -f "$0")"); ROOT=$(readlink -f "$H/../../.."); W=${MAC_LINUX_BUILD:-$HOME/mac-linux-build}/kernel
# the patch directory for a version: exact (51.2), then major.minor of the upstream version, then the major alone,
# then the newest of the same major
patchdir() { local u=${1%%-*} d; for d in "$ROOT/patches/kernel/$u" "$ROOT/patches/kernel/${u%.*}" \
    $(ls -d "$ROOT/patches/kernel/${u%%.*}"* 2>/dev/null | sort -V | tac); do [ -d "$d" ] && { echo "$d"; return; }; done; }
V=${1:?version, e.g. 7.2.13-200.fc44}; R=${2:-mac1}
KV=${V%%-*}; S=$W/srpm/kernel-$V.src.rpm; B=$W/rpmbuild
mkdir -p "$W/srpm"
"$H/../fetch-srpm.sh" kernel "$V" "$S"
PD=$(patchdir "$V"); [ -n "$PD" ] || { echo "no patches for kernel ${V%%-*} in $ROOT/patches/kernel"; exit 1; }
PLAIN=${PLAIN:-}       # PLAIN=1: the fixes only (see the top of this file)
PATCHES=("$PD"/[0-9]*.patch); [ -n "$PLAIN" ] || PATCHES+=("$PD"/extras/[0-9]*.patch)
rm -rf "$B"; mkdir -p "$B"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
(cd "$B/SOURCES" && rpm2cpio "$S" | cpio -idm --quiet && mv kernel.spec ../SPECS/)
SPEC=$B/SPECS/kernel.spec
grep -q '^# define buildid \.local$' "$SPEC" || { echo "buildid line not found in kernel.spec"; exit 1; }
python3 -I - "$SPEC" "$R" "$PLAIN" <<'PY'
import sys
p, r, plain = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p).read()
# Clang + ThinLTO, as CachyOS builds its kernels: the spec's own options
# (--with toolchain_clang --with clang_lto), defined at the very top because the spec tests them at once.
# DKMS modules (facetimehd) are then built with LLVM=1 by dkms itself.
if not plain:
  s = ("# mac-linux: Clang + ThinLTO (packaging/fedora/kernel/make-srpm.sh)\n"
       "%define _with_toolchain_clang --with-toolchain_clang\n"
       "%define _with_clang_lto --with-clang_lto\n") + s
s = s.replace("# define buildid .local\n", f"""%define buildid .{r}
# mac-linux build: the patch series is in linux-kernel-test.patch;
# only the base kernel and kernel-devel are built (a build service cannot pass --with/--without options)
%define _with_baseonly --with-baseonly
%define _without_debug --without-debug
# debuginfo stays on: without it the spec turns off every CONFIG_DEBUG_INFO*, BTF included, and with it sched_ext
# and BPF CO-RE tools (no /sys/kernel/btf/vmlinux without it)
@MARCH@%define _without_selftests --without-selftests
%define _without_perf --without-perf
%define _without_libperf --without-libperf
%define _without_tools --without-tools
%define _without_ynl --without-ynl
%define _without_doc --without-doc
%define _without_kabichk --without-kabichk
%define _without_kabidwchk --without-kabidwchk
%define _without_efiuki --without-efiuki
%define _without_dtbloader --without-dtbloader
%define _without_cross_headers --without-cross_headers
""".replace("@MARCH@", "" if plain else "# compiled for Haswell and later (every Mac this project covers)\n%global kcflags -march=haswell\n"), 1)
open(p, "w").write(s)
PY
cat "${PATCHES[@]}" > "$B/SOURCES/linux-kernel-test.patch"
[ -n "$PLAIN" ] || cp "$H/kernel-local" "$B/SOURCES/kernel-local"     # the extra config choices (Source3001)
# test-apply on Fedora's tree: only the files that Fedora's patch or ours touch are unpacked (the whole tree is 1.7 GB,
# and /tmp is often in RAM). Every patch is tried, so that all those that need work are listed, not only the first.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
RP=$B/SOURCES/patch-${KV%.*}-redhat.patch
sed -n -E 's#^(---|\+\+\+) [ab]/([^[:space:]]+).*#\2#p; s#^rename from ##p' "$RP" "$B/SOURCES/linux-kernel-test.patch" | sort -u | \
  sed "s#^#linux-$KV/#" > "$T/files"
tar -xJf "$B/SOURCES/linux-$KV.tar.xz" -C "$T" -T "$T/files" 2>/dev/null || true     # new files are not in the tarball
cd "$T/linux-$KV"
patch -p1 -s < "$RP" || { echo "Fedora's own patch does not apply: unexpected"; exit 1; }
bad=0
for p in "${PATCHES[@]}"; do
  if ! out=$(patch -p1 -f --dry-run < "$p"); then
    echo "DOES NOT APPLY: $(basename "$p")"; echo "$out" | grep -i -E "fail|can't find" || true; bad=1
  elif grep -q fuzz <<< "$out"; then
    echo "applies only with fuzz, check it: $(basename "$p")"; grep fuzz <<< "$out"; bad=1
  fi
  patch -p1 -f -s < "$p" >/dev/null || true
done
cd "$H"
[ $bad = 0 ] || exit 2
echo "== all ${#PATCHES[@]} patches apply cleanly on kernel-$V"
rpmbuild -bs --define "_topdir $B" "$SPEC" | tail -1
