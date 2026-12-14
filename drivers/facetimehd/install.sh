#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Install this facetimehd through DKMS, replacing whatever facetimehd version DKMS has, for every installed
# kernel that has its build files (the kernel's -devel package); then reload the driver. DKMS rebuilds it for
# future kernels by itself. Close every application that uses the camera first.
#   sudo ./install.sh
#   sudo ./install.sh --remove   remove it from DKMS and from the installed kernels
# The firmware and the calibration file the camera needs are not part of this: see README.md.
set -e
[ "$(id -u)" = 0 ] || { echo "system level: run with sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")")
V=$(sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' "$H/dkms.conf")
for old in $(dkms status facetimehd 2>/dev/null | sed -n 's|^facetimehd/\([^,]*\),.*|\1|p' | sort -u); do
  dkms remove "facetimehd/$old" --all >/dev/null && echo "removed facetimehd/$old"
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
  else echo "FAILED  facetimehd/$V for $k (see /var/lib/dkms/facetimehd/$V/build/make.log)"; fi
done
if rmmod facetimehd 2>/dev/null; then modprobe facetimehd; else echo "the camera is in use, or the driver was not loaded: it is loaded at the next boot"; fi
sleep 1; echo "loaded: facetimehd $(cat /sys/module/facetimehd/version 2>/dev/null)"; dkms status facetimehd
