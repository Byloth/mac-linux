#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-gpu-prefs: keeps the firmware starting with the panel on the integrated GPU
# Installs only this; see README.md in this directory for what it is and what it needs.
#   sudo ./install.sh            install and enable (system level)
#   sudo ./install.sh --remove   disable and remove
# WRITES A FIRMWARE VARIABLE when it runs at boot (only if the variable is missing). For models with two GPUs only.
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "system level: run with sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")")
U=/etc/systemd/system/mac-gpu-prefs.service; X=/usr/local/libexec/mac-gpu-prefs
if [ "${1:-}" = --remove ]; then systemctl disable mac-gpu-prefs.service 2>/dev/null || true; rm -fv $U $X; systemctl daemon-reload; exit 0; fi
grep -qs Apple /sys/class/dmi/id/sys_vendor && grep -qsE '^0x(1002|10de)$' /sys/bus/pci/devices/0000:01:00.0/vendor \
  || { echo "not a Mac with a discrete GPU: not installing"; exit 1; }
install -D -m 0755 "$H/mac-gpu-prefs" $X; install -D -m 0644 "$H/mac-gpu-prefs.service" $U
restorecon $X $U 2>/dev/null || true
systemctl daemon-reload; systemctl enable mac-gpu-prefs.service
if [ -e /sys/firmware/efi/efivars/gpu-power-prefs-fa4ce28d-b62f-4c99-9cc3-6815686e30f9 ]; then
  echo "the variable is present now: nothing to do until it is cleared"
else echo "the variable is missing: it will be written at the next boot, and the firmware follows it from the one after"; fi
