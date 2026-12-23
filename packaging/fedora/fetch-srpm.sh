#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Downloads Fedora's source package NAME-VERSION and checks Fedora's signature on it. Used by the make-srpm.sh scripts.
#   ./fetch-srpm.sh NAME VERSION FILE          e.g. ./fetch-srpm.sh mutter 51.1-1.fc45 /somewhere/mutter-51.1-1.fc45.src.rpm
# From Fedora's repositories if they still have that version (they keep the release's and the newest update only),
# otherwise from Koji, Fedora's build service, which keeps every build: the package without its signature, and the
# signature as a separate file. The two are joined here; the result is the very file the repositories had, and
# rpm checks it against Fedora's key as usual. FILE is only created if the check succeeds.
set -e
N=${1:?name}; V=${2:?version-release}; S=${3:?file}
if [ -f "$S" ]; then rpm -K "$S"; exit; fi
T=$(mktemp -d "$(dirname "$S")/fetch.XXXXXX"); trap 'rm -rf "$T"' EXIT
F=$N-$V.src.rpm; K=https://kojipkgs.fedoraproject.org/packages/$N/${V%%-*}/${V#*-}
if ! (cd "$T" && dnf download -q --source --setopt=disable_excludes='*' "$N-$V") || [ ! -f "$T/$F" ]; then
  echo "dnf cannot provide $F (the repositories keep only the newest update): taking it from Koji"
  curl -fsSL -o "$T/unsigned" "$K/src/$F"
  for id in $(curl -fsSL "$K/data/sigcache/" | grep -oE '"[0-9a-f]{8}/"' | tr -d '"/'); do
    curl -fsSL -o "$T/sig" "$K/data/sigcache/$id/src/$F.sig" || continue
    # an RPM file is: lead (96 bytes), signature header (padded to 8 bytes), header, payload; put the signed one in
    python3 -I - "$T/unsigned" "$T/sig" "$T/$F" <<'PY'
import struct, sys
u, sig = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read()
if u[:4] != b"\xed\xab\xee\xdb" or not u[96:99] == sig[:3] == b"\x8e\xad\xe8":
    sys.exit("not an RPM file and its signature header")
entries, size = struct.unpack(">II", u[104:112])
end = 96 + 16 + 16 * entries + size
end += -end % 8
open(sys.argv[3], "wb").write(u[:96] + sig + u[end:])
PY
    rpm -K "$T/$F" >/dev/null 2>&1 && break
  done
fi
rpm -K "$T/$F" || { echo "no copy of $F with a valid Fedora signature"; exit 1; }
mv "$T/$F" "$S"
