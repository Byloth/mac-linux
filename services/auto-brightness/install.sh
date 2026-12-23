#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-autobrightness: automatic panel brightness that learns from corrections
# Installs only this; see README.md in this directory for what it is and what it needs.
#   ./install.sh            install or update, enable and start (user level, no sudo)
#   ./install.sh --remove   stop and remove
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); U=~/.config/systemd/user
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-autobrightness.service 2>/dev/null || true
  rm -fv ~/.local/bin/mac-autobrightness $U/mac-autobrightness.service; systemctl --user daemon-reload
  echo "GNOME's own automatic brightness is still off; to have it back:"
  echo "  gsettings reset org.gnome.settings-daemon.plugins.power ambient-enabled"; exit 0
fi
schema() { local s=~/.local/share/glib-2.0/schemas   # the settings schema the services share (per user)
  install -D -m 0644 "$H/../../settings/io.github.byloth.mac-linux.gschema.xml" "$s/io.github.byloth.mac-linux.gschema.xml"
  glib-compile-schemas "$s"; }
schema
gsettings set org.gnome.settings-daemon.plugins.power ambient-enabled false    # GNOME's own, replaced by this
[ -d ~/.local/share/gnome-shell/extensions/brightness-sync@mac-linux ] || echo "NOTE: also install the brightness-sync extension (../../gnome-shell-extensions/install.sh brightness-sync)"
install -D -m 0755 "$H/mac-autobrightness" ~/.local/bin/mac-autobrightness
install -D -m 0644 "$H/mac-autobrightness.service" $U/mac-autobrightness.service
systemctl --user daemon-reload
systemctl --user enable mac-autobrightness.service
systemctl --user restart mac-autobrightness.service
sleep 2; systemctl --user --no-pager status mac-autobrightness.service | grep -m1 "Active:"
