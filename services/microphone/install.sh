#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-mic: internal microphone with calibration and noise reduction; follows a headset microphone
# Installs only this; see README.md in this directory for what it is and what it needs.
#   ./install.sh            install or update, enable, start, make it the default input (user level, no sudo)
#   ./install.sh --remove   stop and remove (the raw microphone becomes the default input again)
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
[ "$(id -u)" != 0 ] || { echo "user level: run without sudo"; exit 1; }
H=$(dirname "$(readlink -f "$0")"); U=~/.config/systemd/user
RAW=alsa_input.pci-0000_00_1b.0.capture.0.0
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-mic.service mac-mic-jack.service 2>/dev/null || true
  rm -fv $U/mac-mic.service $U/mac-mic-jack.service ~/.local/bin/mac-mic-jack ~/.config/pipewire/mac-mic.conf \
         ~/.config/wireplumber/wireplumber.conf.d/52-mac-mic.conf ~/.config/pipewire/pipewire.conf.d/10-mac-quantum.conf
  systemctl --user daemon-reload; pactl set-default-source "$RAW" 2>/dev/null || true; exit 0
fi
# labels in the session's language where a translation exists (../translations/LANG.sed), English otherwise
loc() { local t="$H/../translations/$(echo "${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}" | cut -c1-2).sed"
  mkdir -p "$(dirname "$2")"; if [ -f "$t" ]; then sed -f "$t" "$1" > "$2"; else cp "$1" "$2"; fi; chmod 0644 "$2"; }
loc "$H/mac-mic.conf" ~/.config/pipewire/mac-mic.conf
install -D -m 0644 "$H/mac-mic.service" $U/mac-mic.service
install -D -m 0644 "$H/mac-mic-jack.service" $U/mac-mic-jack.service
install -D -m 0755 "$H/mac-mic-jack" ~/.local/bin/mac-mic-jack
# the playback device stays the clock master and the quantum stays put when the microphone opens, so that it does
# not click in what is playing: effective when WirePlumber and PipeWire next start
install -D -m 0644 "$H/52-mac-mic.conf" ~/.config/wireplumber/wireplumber.conf.d/52-mac-mic.conf
install -D -m 0644 "$H/10-mac-quantum.conf" ~/.config/pipewire/pipewire.conf.d/10-mac-quantum.conf
systemctl --user daemon-reload
systemctl --user enable mac-mic.service mac-mic-jack.service
systemctl --user restart mac-mic.service mac-mic-jack.service
for i in 1 2 3 4 5 6; do pactl list short sources | grep -q "mac_mic\s" && break; sleep 1; done
pactl set-default-source mac_mic
echo "default input: $(pactl get-default-source)"
