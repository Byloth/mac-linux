#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-sleep: suspend that turns into hibernation after a while on battery
# Installs only this; see README.md in this directory for what it is and what it needs.
#   sudo ./install.sh            install (system level)
#   sudo ./install.sh --remove   remove: suspend is plain suspend again
# Hibernation itself must already work (swap file, initramfs, kernel patch 0032): see README.md. The wrapper
# checks this before every suspend and falls back to a plain suspend, so installing it early is harmless.
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "system level: run with sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")")
X=/usr/local/libexec/mac-sleep; D=/etc/systemd/system/systemd-suspend.service.d/10-mac-standby.conf
K=/usr/lib/systemd/system-sleep/mac-bootflag-sleep.sh
if [ "${1:-}" = --remove ]; then rm -fv $D $X $K /etc/mac-standby-test /run/systemd/sleep.conf.d/90-mac-standby.conf; systemctl daemon-reload; exit 0; fi
install -D -m 0755 "$H/mac-sleep" $X
install -D -m 0755 "$H/mac-bootflag-sleep.sh" $K
install -D -m 0644 "$H/10-mac-standby.conf" $D
restorecon $X $K $D 2>/dev/null || true
systemctl daemon-reload
S=$(systemctl cat systemd-suspend.service | grep '^ExecStart=/' | tail -1 | cut -d= -f2 | cut -d' ' -f1)
echo "suspend now runs: $S ($([ -x "$S" ] && echo present || echo MISSING: do not suspend, run this script with --remove))"
