#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-daylight: wallpaper and dark style that follow sunrise and sunset
# Installs only this; see README.md in this directory for what it is and what it needs.
#   ./install.sh            install or update, enable and start (user level, no sudo)
#   ./install.sh --remove   stop and remove
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); U=~/.config/systemd/user
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-daylight.service 2>/dev/null || true
  rm -fv ~/.local/bin/mac-daylight $U/mac-daylight.service; systemctl --user daemon-reload; exit 0
fi
schema() { local s=~/.local/share/glib-2.0/schemas   # the settings schema the services share (per user)
  install -D -m 0644 "$H/../../settings/io.github.byloth.mac-linux.gschema.xml" "$s/io.github.byloth.mac-linux.gschema.xml"
  glib-compile-schemas "$s"; }
schema
install -D -m 0755 "$H/mac-daylight" ~/.local/bin/mac-daylight
install -D -m 0644 "$H/mac-daylight.service" $U/mac-daylight.service
systemctl --user daemon-reload
systemctl --user enable mac-daylight.service
systemctl --user restart mac-daylight.service
sleep 2; systemctl --user --no-pager status mac-daylight.service | grep -m1 "Active:"
