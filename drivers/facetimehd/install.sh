#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Install this facetimehd through DKMS, replacing whatever facetimehd version DKMS has, for every installed
# kernel that has its build files (the kernel's -devel package); then reload the driver. DKMS rebuilds it for
# future kernels by itself. Close every application that uses the camera first.
#   sudo ./install.sh
#   sudo ./install.sh --remove   remove it from DKMS and from the installed kernels
# The firmware and the calibration file the camera needs are not part of this: see README.md.
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "system level: run with sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")")
V=$(sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' "$H/dkms.conf")
if [ "${1:-}" != --remove ]; then
  # build it once elsewhere: the installed driver is touched only if the new one compiles
  R=$(uname -r); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
  [ -e "/lib/modules/$R/build/Makefile" ] || { echo "no build files for the running kernel $R (install its kernel-devel package): nothing was changed"; exit 1; }
  (cd "$H" && cp fthd_*.c fthd_*.h Makefile "$T/")
  CC=; if grep -q '^CONFIG_CC_IS_CLANG=y' "/lib/modules/$R/build/include/config/auto.conf" 2>/dev/null; then CC=LLVM=1; fi
  make -C "/lib/modules/$R/build" M="$T" $CC modules >"$T/log" 2>&1 ||
    { tail -20 "$T/log"; echo "it does not build for $R: nothing was changed"; exit 1; }
fi
for old in $(dkms status facetimehd 2>/dev/null | sed -n 's|^facetimehd/\([^,: ]*\)[,:].*|\1|p' | sort -u); do
  dkms remove "facetimehd/$old" --all >/dev/null; echo "removed facetimehd/$old"
  rm -rf "/usr/src/facetimehd-$old"
done
if [ "${1:-}" = --remove ]; then rmmod facetimehd 2>/dev/null || true; exit 0; fi
rm -rf "/usr/src/facetimehd-$V"; mkdir -p "/usr/src/facetimehd-$V"
(cd "$H" && cp fthd_*.c fthd_*.h Makefile LICENSE dkms.conf "/usr/src/facetimehd-$V/")
restorecon -R "/usr/src/facetimehd-$V" 2>/dev/null || true
dkms add "facetimehd/$V" >/dev/null
for k in $(ls /lib/modules); do
  [ -e "/lib/modules/$k/build/Makefile" ] || { echo "skipped $k: no build files (install its kernel-devel package)"; continue; }
  if dkms install "facetimehd/$V" -k "$k" >/dev/null 2>&1; then echo "OK      facetimehd/$V for $k"
  else echo "FAILED  facetimehd/$V for $k (see /var/lib/dkms/facetimehd/$V/build/make.log)"; fail=1; fi
done
if rmmod facetimehd 2>/dev/null; then modprobe facetimehd; else echo "the camera is in use, or the driver was not loaded: it is loaded at the next boot"; fi
sleep 1; echo "loaded: facetimehd $(cat /sys/module/facetimehd/version 2>/dev/null)"; dkms status facetimehd
exit "${fail:-0}"
