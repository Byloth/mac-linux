#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Install the settings schema the services share (io.github.byloth.mac-linux).
#   ./install.sh                 for the current user (no sudo)
#   sudo ./install.sh            for every user of the machine
#   the same with --remove       remove it (the stored values stay in dconf)
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
H=$(dirname "$(readlink -f "$0")"); F=io.github.byloth.mac-linux.gschema.xml
if [ "$(id -u)" = 0 ]; then S=/usr/share/glib-2.0/schemas; else S=~/.local/share/glib-2.0/schemas; fi
if [ "${1:-}" = --remove ]; then rm -fv "$S/$F"; else install -D -m 0644 "$H/$F" "$S/$F"; fi
glib-compile-schemas "$S"; echo "schemas compiled in $S"
