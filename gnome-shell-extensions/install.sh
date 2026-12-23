#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Install one of the Shell extensions of this directory for the current user (no sudo), and enable it.
#   ./install.sh NAME            NAME = app-usage | brightness-sync | dgpu-indicator | window-memory
#   ./install.sh NAME --remove   disable and remove it
# A newly installed extension is loaded at the next login.
set -e
case "${2:-}" in ""|--remove) ;; *) echo "unknown option: $2"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); E=${1:?name of the extension}@mac-linux
[ -d "$H/$E" ] || { echo "no such extension: $1 (available: $(ls -d "$H"/*@mac-linux | sed 's|.*/||; s|@mac-linux||' | tr '\n' ' '))"; exit 1; }
D=~/.local/share/gnome-shell/extensions/$E
if [ "${2:-}" = --remove ]; then gnome-extensions disable "$E" 2>/dev/null || true; rm -rfv "$D"; exit 0; fi
rm -rf "$D"; mkdir -p "$(dirname "$D")"; cp -r "$H/$E" "$D"
# enabled in the settings even when the running Shell does not know the extension yet
gnome-extensions enable "$E" 2>/dev/null || gsettings set org.gnome.shell enabled-extensions \
  "$(python3 -I -c "import ast,sys; l=ast.literal_eval(sys.argv[1] or '[]'); print(l if sys.argv[2] in l else l+[sys.argv[2]])" \
     "$(gsettings get org.gnome.shell enabled-extensions | sed 's/^@as //')" "$E")"
echo "installed in $D; log out and in to load it"
