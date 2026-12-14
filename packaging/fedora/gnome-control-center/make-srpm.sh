#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds the source RPM of the patched gnome-control-center from Fedora's own:
#   Fedora's gnome-control-center source RPM for VERSION + the patches of this repository + a release suffix.
#   ./make-srpm.sh VERSION [RELTAG]          e.g. ./make-srpm.sh 51.1-1.fc45 mac1
# Result: rpmbuild/SRPMS/gnome-control-center-VERSION.RELTAG.src.rpm in the work directory. No sudo.
#
# The patches are first test-applied on the upstream tarball: if one does not apply, it stops there and nothing is built.
#
# Patches: the directory of this repository that matches the version, patches/gnome-control-center/VERSION, or the one of the
# same major version when there is none for the exact version.
# Work directory: $MAC_LINUX_BUILD/gnome-control-center (default ~/mac-linux-build/gnome-control-center): the downloaded source package is kept
# in srpm/, the result is in rpmbuild/SRPMS/. Nothing is written inside the repository.
set -e
H=$(dirname "$(readlink -f "$0")"); ROOT=$(readlink -f "$H/../../.."); W=${MAC_LINUX_BUILD:-$HOME/mac-linux-build}/gnome-control-center
# the patch directory for a version: exact (51.2), then major.minor of the upstream version, then the major alone,
# then the newest of the same major
patchdir() { local u=${1%%-*} d; for d in "$ROOT/patches/gnome-control-center/$u" "$ROOT/patches/gnome-control-center/${u%.*}" \
    $(ls -d "$ROOT/patches/gnome-control-center/${u%%.*}"* 2>/dev/null | sort -V | tac); do [ -d "$d" ] && { echo "$d"; return; }; done; }
V=${1:?version, e.g. 50.4-1.fc44}; R=${2:-mac1}
S=$W/srpm/gnome-control-center-$V.src.rpm; B=$W/rpmbuild
mkdir -p "$W/srpm"
if [ ! -f "$S" ]; then
  (cd "$W/srpm" && dnf download -q --source --setopt=disable_excludes='*' "gnome-control-center-$V") || \
    curl -fL -o "$S" "https://kojipkgs.fedoraproject.org/packages/gnome-control-center/${V%%-*}/${V#*-}/src/gnome-control-center-$V.src.rpm"
fi
rpm -K "$S"
rm -rf "$B"; mkdir -p "$B"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
(cd "$B/SOURCES" && rpm2cpio "$S" | cpio -idm --quiet && mv gnome-control-center.spec ../SPECS/)
SPEC=$B/SPECS/gnome-control-center.spec
PD=$(patchdir "$V")
[ -n "$PD" ] || { echo "no patches for gnome-control-center ${V%%-*} in $ROOT/patches/gnome-control-center"; exit 1; }
mapfile -t P < <(cd "$PD" && ls [0-9]*.patch)
[ ${#P[@]} -gt 0 ] || { echo "no patches in $PD"; exit 1; }
cp "${P[@]/#/$PD/}" "$B/SOURCES/"
# test-apply on the tarball, without fuzz
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tar -xf "$B"/SOURCES/gnome-control-center-*.tar.xz -C "$T"
for p in "${P[@]}"; do
  patch -d "$T"/gnome-control-center-* -p1 -F0 -s --dry-run < "$B/SOURCES/$p" >/dev/null || { echo "$p does not apply"; exit 1; }
  patch -d "$T"/gnome-control-center-* -p1 -F0 -s < "$B/SOURCES/$p" >/dev/null
done
echo "== all ${#P[@]} patches apply cleanly on gnome-control-center $V"
python3 -I - "$SPEC" "$R" "${P[@]}" <<'PY'
import re, sys
spec, rel, patches = sys.argv[1], sys.argv[2], sys.argv[3:]
s = open(spec).read()
s, n = re.subn(r'(?m)^Release:(\s+)%autorelease$', rf'Release:\g<1>%{{autorelease}}.{rel}', s)
assert n == 1, "Release line not found"
lines = "".join(f"Patch{1000 + i}:      {p}\n" for i, p in enumerate(patches))
s, n = re.subn(r'(?m)^(Source0:.*\n)', lambda m: m.group(1) + "# mac-linux patches\n" + lines, s, count=1)
assert n == 1, "Source0 line not found"
open(spec, "w").write(s)
PY
grep -nE '^(Release|Patch1)' "$SPEC"
rpmbuild -bs --define "_topdir $B" "$SPEC" | tail -1
