#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds the source RPM of the patched mutter from Fedora's own:
#   Fedora's mutter source RPM for VERSION + the patches of this repository + a release suffix.
#   ./make-srpm.sh VERSION [RELTAG]          e.g. ./make-srpm.sh 51.1-1.fc45 mac1
# Result: rpmbuild/SRPMS/mutter-VERSION.RELTAG.src.rpm in the work directory. No sudo.
#
# The patches are first test-applied after Fedora's own patches: if one does not apply, it stops there and nothing is built.
#
# Patches: the directory of this repository that matches the version, patches/mutter/VERSION, or the one of the
# same major version when there is none for the exact version.
# Work directory: $MAC_LINUX_BUILD/mutter (default ~/mac-linux-build/mutter): the downloaded source package is kept
# in srpm/, the result is in rpmbuild/SRPMS/. Nothing is written inside the repository.
set -e
H=$(dirname "$(readlink -f "$0")"); ROOT=$(readlink -f "$H/../../.."); W=${MAC_LINUX_BUILD:-$HOME/mac-linux-build}/mutter
# the patch directory for a version: exact (51.2), then major.minor of the upstream version, then the major alone,
# then the newest of the same major
patchdir() { local u=${1%%-*} d; for d in "$ROOT/patches/mutter/$u" "$ROOT/patches/mutter/${u%.*}" \
    $(ls -d "$ROOT/patches/mutter/${u%%.*}"* 2>/dev/null | sort -V | tac); do [ -d "$d" ] && { echo "$d"; return; }; done; }
V=${1:?version, e.g. 50.6-2.fc44}; R=${2:-mac1}
S=$W/srpm/mutter-$V.src.rpm; B=$W/rpmbuild
mkdir -p "$W/srpm"
if [ ! -f "$S" ]; then
  (cd "$W/srpm" && dnf download -q --source --setopt=disable_excludes='*' "mutter-$V") || \
    curl -fL -o "$S" "https://kojipkgs.fedoraproject.org/packages/mutter/${V%%-*}/${V#*-}/src/mutter-$V.src.rpm"
fi
rpm -K "$S"
rm -rf "$B"; mkdir -p "$B"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
(cd "$B/SOURCES" && rpm2cpio "$S" | cpio -idm --quiet && mv mutter.spec ../SPECS/)
SPEC=$B/SPECS/mutter.spec
PD=$(patchdir "$V")
[ -n "$PD" ] || { echo "no patches for mutter ${V%%-*} in $ROOT/patches/mutter"; exit 1; }
mapfile -t P < <(cd "$PD" && ls [0-9]*.patch)
[ ${#P[@]} -gt 0 ] || { echo "no patches in $PD"; exit 1; }
cp "${P[@]/#/$PD/}" "$B/SOURCES/"
# test-apply: tarball, then Fedora's patches in spec order, then ours, without fuzz
mapfile -t F < <(sed -n 's/^Patch[0-9]*:[[:space:]]*//p' "$SPEC")
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tar -xf "$B"/SOURCES/mutter-*.tar.xz -C "$T"
for p in "${F[@]}" "${P[@]}"; do
  patch -d "$T"/mutter-* -p1 -F0 -s < "$B/SOURCES/$p" >/dev/null || { echo "$p does not apply"; exit 1; }
done
echo "== Fedora's ${#F[@]} and our ${#P[@]} patches apply cleanly on mutter $V"
python3 -I - "$SPEC" "$R" "${P[@]}" <<'PY'
import re, sys
spec, rel, patches = sys.argv[1], sys.argv[2], sys.argv[3:]
s = open(spec).read()
s, n = re.subn(r'(?m)^Release:(\s+)%autorelease$', rf'Release:\g<1>%{{autorelease}}.{rel}', s)
assert n == 1, "Release line not found"
lines = "# mac-linux patches\n" + "".join(f"Patch:         {p}\n" for p in patches)
# after Fedora's last patch, or after the last Source line when Fedora adds none (51.1)
last = list(re.finditer(r'(?m)^Patch[0-9]*:.*\n', s)) or list(re.finditer(r'(?m)^Source[0-9]*:.*\n', s))
assert last, "no Patch or Source line found"
i = last[-1].end()
s = s[:i] + lines + s[i:]
open(spec, "w").write(s)
PY
grep -nE '^(Release|Patch)' "$SPEC"
rpmbuild -bs --define "_topdir $B" "$SPEC" | tail -1
