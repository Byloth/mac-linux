#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-power-profile-memory: one power profile for battery, one for external power
# Installs only this; see README.md in this directory for what it is and what it needs.
#   ./install.sh            install or update, enable and start (user level, no sudo)
#   ./install.sh --remove   stop and remove
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); U=~/.config/systemd/user
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-power-profile-memory.service 2>/dev/null || true
  rm -fv ~/.local/bin/mac-power-profile-memory $U/mac-power-profile-memory.service; systemctl --user daemon-reload; exit 0
fi

install -D -m 0755 "$H/mac-power-profile-memory" ~/.local/bin/mac-power-profile-memory
install -D -m 0644 "$H/mac-power-profile-memory.service" $U/mac-power-profile-memory.service
systemctl --user daemon-reload
systemctl --user enable mac-power-profile-memory.service
systemctl --user restart mac-power-profile-memory.service
sleep 2; systemctl --user --no-pager status mac-power-profile-memory.service | grep -m1 "Active:"
