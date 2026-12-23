#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds the source RPM of the patched malcontent from Fedora's own:
#   Fedora's malcontent source RPM for VERSION + the patches of this repository + a release suffix.
#   ./make-srpm.sh VERSION [RELTAG]          e.g. ./make-srpm.sh 0.14.0-8.fc45 mac1
# Result: rpmbuild/SRPMS/malcontent-VERSION.RELTAG.src.rpm in the work directory. No sudo.
#
# The patches are first test-applied on the upstream tarball: if one does not apply, it stops there and nothing is built.
#
# Patches: the directory of this repository that matches the version, patches/malcontent/VERSION, or the one of the
# same major version when there is none for the exact version.
# Work directory: $MAC_LINUX_BUILD/malcontent (default ~/mac-linux-build/malcontent): the downloaded source package is kept
# in srpm/, the result is in rpmbuild/SRPMS/. Nothing is written inside the repository.
# Exit status: 2 = a patch needs work, 1 = anything else (no signed source package, a missing tool, ...)
set -e
H=$(dirname "$(readlink -f "$0")"); ROOT=$(readlink -f "$H/../../.."); W=${MAC_LINUX_BUILD:-$HOME/mac-linux-build}/malcontent
# the patch directory for a version: exact (51.2), then major.minor of the upstream version, then the major alone,
# then the newest of the same major
patchdir() { local u=${1%%-*} d; for d in "$ROOT/patches/malcontent/$u" "$ROOT/patches/malcontent/${u%.*}" \
    $(ls -d "$ROOT/patches/malcontent/${u%%.*}"* 2>/dev/null | sort -V | tac); do [ -d "$d" ] && { echo "$d"; return; }; done; }
V=${1:?version, e.g. 0.14.0-8.fc45}; R=${2:-mac1}
S=$W/srpm/malcontent-$V.src.rpm; B=$W/rpmbuild
mkdir -p "$W/srpm"
"$H/../fetch-srpm.sh" malcontent "$V" "$S"
rm -rf "$B"; mkdir -p "$B"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
(cd "$B/SOURCES" && rpm2cpio "$S" | cpio -idm --quiet && mv malcontent.spec ../SPECS/)
SPEC=$B/SPECS/malcontent.spec
PD=$(patchdir "$V"); [ -n "$PD" ] || { echo "no patches for malcontent in $ROOT/patches/malcontent"; exit 1; }
mapfile -t P < <(cd "$PD" && ls [0-9]*.patch)
[ ${#P[@]} -gt 0 ] || { echo "no patches"; exit 1; }
cp "${P[@]/#/$PD/}" "$B/SOURCES/"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tar -xf "$B"/SOURCES/malcontent-*.tar.xz -C "$T"
mapfile -t FP < <(grep -E '^Patch[0-9]*:' "$SPEC" | awk '{print $2}')
bad=0
for p in "${FP[@]}" "${P[@]}"; do    # all of them, so that every patch that needs work is listed
  patch -d "$T"/malcontent-* -p1 -F0 -f -s < "$B/SOURCES/$p" >/dev/null || { echo "$p does not apply"; bad=1; }
done
[ $bad = 0 ] || exit 2
echo "== Fedora's ${#FP[@]} and our ${#P[@]} patches apply cleanly on malcontent $V"
python3 -I - "$SPEC" "$R" "${P[@]}" <<'PY'
import re, sys
spec, rel, patches = sys.argv[1], sys.argv[2], sys.argv[3:]
s = open(spec).read()
s, n = re.subn(r'(?m)^Release:(\s+)%autorelease$', rf'Release:\g<1>%{{autorelease}}.{rel}', s)
assert n == 1, "Release line not found"
lines = "".join(f"Patch{100 + i}:       {p}\n" for i, p in enumerate(patches))
# after Fedora's last Patch line (autosetup -p1 applies them in order)
last = list(re.finditer(r'(?m)^Patch[0-9]*:.*\n', s))[-1]
s = s[:last.end()] + "# mac-linux patches\n" + lines + s[last.end():]
open(spec, "w").write(s)
PY
grep -nE '^(Release|Patch)' "$SPEC"
rpmbuild -bs --define "_topdir $B" "$SPEC" | tail -1
