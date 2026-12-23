#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds the source RPM of the patched tuned from Fedora's own:
#   Fedora's tuned source RPM for VERSION + the patches of this repository + a release suffix.
#   ./make-srpm.sh VERSION [RELTAG]          e.g. ./make-srpm.sh 2.29.0-1.fc45 mac1
# Result: rpmbuild/SRPMS/tuned-VERSION.RELTAG.src.rpm in the work directory. No sudo.
#
# The patches are first test-applied on the upstream tarball: if one does not apply, it stops there and nothing is built.
#
# Patches: the directory of this repository that matches the version, patches/tuned/VERSION, or the one of the
# same major version when there is none for the exact version.
# Work directory: $MAC_LINUX_BUILD/tuned (default ~/mac-linux-build/tuned): the downloaded source package is kept
# in srpm/, the result is in rpmbuild/SRPMS/. Nothing is written inside the repository.
# Exit status: 2 = a patch needs work, 1 = anything else (no signed source package, a missing tool, ...)
set -e
H=$(dirname "$(readlink -f "$0")"); ROOT=$(readlink -f "$H/../../.."); W=${MAC_LINUX_BUILD:-$HOME/mac-linux-build}/tuned
# the patch directory for a version: exact (51.2), then major.minor of the upstream version, then the major alone,
# then the newest of the same major
patchdir() { local u=${1%%-*} d; for d in "$ROOT/patches/tuned/$u" "$ROOT/patches/tuned/${u%.*}" \
    $(ls -d "$ROOT/patches/tuned/${u%%.*}"* 2>/dev/null | sort -V | tac); do [ -d "$d" ] && { echo "$d"; return; }; done; }
V=${1:?version, e.g. 2.28.0-1.fc45}; R=${2:-mac1}
S=$W/srpm/tuned-$V.src.rpm; B=$W/rpmbuild
mkdir -p "$W/srpm"
"$H/../fetch-srpm.sh" tuned "$V" "$S"
rm -rf "$B"; mkdir -p "$B"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
(cd "$B/SOURCES" && rpm2cpio "$S" | cpio -idm --quiet && mv tuned.spec ../SPECS/)
SPEC=$B/SPECS/tuned.spec
PD=$(patchdir "$V"); [ -n "$PD" ] || { echo "no patches for tuned in $ROOT/patches/tuned"; exit 1; }
mapfile -t P < <(cd "$PD" && ls [0-9]*.patch)
[ ${#P[@]} -gt 0 ] || { echo "no patches"; exit 1; }
cp "${P[@]/#/$PD/}" "$B/SOURCES/"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tar -xf "$B"/SOURCES/tuned-*.tar.gz -C "$T"
bad=0
for p in "${P[@]}"; do    # all of them, so that every patch that needs work is listed
  patch -d "$T"/tuned-* -p1 -F0 -f -s < "$B/SOURCES/$p" >/dev/null || { echo "$p does not apply"; bad=1; }
done
[ $bad = 0 ] || exit 2
echo "== all ${#P[@]} patches apply cleanly on tuned $V"
python3 -I - "$SPEC" "$R" "${P[@]}" <<'PY'
import re, sys
spec, rel, patches = sys.argv[1], sys.argv[2], sys.argv[3:]
s = open(spec).read()
s, n = re.subn(r'(?m)^(Release:\s+.*)%\{\?dist\}$', rf'\g<1>%{{?dist}}.{rel}', s)
assert n == 1, "Release line not found"
lines = "".join(f"Patch{1000 + i}: {p}\n" for i, p in enumerate(patches))
s, n = re.subn(r'(?m)^(BuildArch: noarch\n)', lambda m: "# mac-linux patches\n" + lines + m.group(1), s, count=1)
assert n == 1, "BuildArch line not found"
open(spec, "w").write(s)
PY
grep -nE '^(Release|Patch1)' "$SPEC"
rpmbuild -bs --define "_topdir $B" "$SPEC" | tail -1
