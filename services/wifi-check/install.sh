#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-wifi-check: reloads the Wi-Fi driver if its firmware hung during a resume
# Installs only this; see README.md in this directory for what it is and what it needs.
#   sudo ./install.sh            install (system level)
#   sudo ./install.sh --remove   remove
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "system level: run with sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")")
X=/usr/local/libexec/mac-wifi-check; K=/usr/lib/systemd/system-sleep/mac-wifi-check-sleep.sh
if [ "${1:-}" = --remove ]; then rm -fv $X $K; exit 0; fi
install -D -m 0755 "$H/mac-wifi-check" $X; install -D -m 0755 "$H/mac-wifi-check-sleep.sh" $K
restorecon $X $K 2>/dev/null || true
echo "installed: runs 8 s after each resume"
