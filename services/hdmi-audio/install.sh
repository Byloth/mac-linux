#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-dgpu-hdmi-audio: the discrete GPU's audio device only while an external display is connected, with a readable name
# Installs only this; see README.md in this directory for what it is and what it needs.
#   sudo ./install.sh            system part: the script and the udev rule
#   ./install.sh                 user part: the device's name (WirePlumber)
#   the same with --remove       removes that part
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
H=$(dirname "$(readlink -f "$0")")
if [ "$(id -u)" = 0 ]; then
  X=/usr/local/sbin/mac-dgpu-hdmi-audio.sh; R=/etc/udev/rules.d/91-mac-dgpu-hdmi-audio.rules; A=0000:01:00.1
  if [ "${1:-}" = --remove ]; then
    rm -fv $R $X; udevadm control --reload
    [ -e /sys/bus/pci/devices/$A/driver ] || echo $A > /sys/bus/pci/drivers/snd_hda_intel/bind 2>/dev/null || true; exit 0
  fi
  install -D -m 0755 "$H/mac-dgpu-hdmi-audio.sh" $X; install -D -m 0644 "$H/91-mac-dgpu-hdmi-audio.rules" $R
  restorecon $X $R 2>/dev/null || true; udevadm control --reload; $X
  echo "audio device of the discrete GPU: $([ -e /sys/bus/pci/devices/$A/driver ] && echo bound || echo unbound)"; exit 0
fi
C=~/.config/wireplumber/wireplumber.conf.d/52-mac-hdmi-audio.conf
if [ "${1:-}" = --remove ]; then rm -fv $C; exit 0; fi
# labels in the session's language where a translation exists (../translations/LANG.sed), English otherwise
loc() { local t="$H/../translations/$(echo "${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}" | cut -c1-2).sed"
  mkdir -p "$(dirname "$2")"; if [ -f "$t" ]; then sed -f "$t" "$1" > "$2"; else cp "$1" "$2"; fi; chmod 0644 "$2"; }
loc "$H/52-mac-hdmi-audio.conf" $C; echo "installed $C: effective when WirePlumber next starts"
