#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-kbd-backlight: keyboard backlight that follows the light and goes out when idle
# Installs only this; see README.md in this directory for what it is and what it needs.
#   ./install.sh            install or update, enable and start (user level, no sudo)
#   ./install.sh --remove   stop and remove
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); U=~/.config/systemd/user
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-kbd-backlight.service 2>/dev/null || true
  rm -fv ~/.local/bin/mac-kbd-backlight $U/mac-kbd-backlight.service; systemctl --user daemon-reload; exit 0
fi
schema() { local s=~/.local/share/glib-2.0/schemas   # the settings schema the services share (per user)
  install -D -m 0644 "$H/../../settings/io.github.byloth.mac-linux.gschema.xml" "$s/io.github.byloth.mac-linux.gschema.xml"
  glib-compile-schemas "$s"; }
schema
install -D -m 0755 "$H/mac-kbd-backlight" ~/.local/bin/mac-kbd-backlight
install -D -m 0644 "$H/mac-kbd-backlight.service" $U/mac-kbd-backlight.service
systemctl --user daemon-reload
systemctl --user enable mac-kbd-backlight.service
systemctl --user restart mac-kbd-backlight.service
sleep 2; systemctl --user --no-pager status mac-kbd-backlight.service | grep -m1 "Active:"
