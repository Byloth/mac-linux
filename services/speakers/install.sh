#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# mac-speakers: the internal speakers as two pairs with their equalisation; headphones on the same output
# Installs only this; see README.md in this directory for what it is and what it needs.
#   sudo ./install.sh          system part: the module option that gives the woofers their own PCM device
#                              (/etc/modprobe.d/mac-cs4208-split.conf; needs kernel patches 0013 and 0014; effective
#                              from the next boot). Without it the service runs in plain stereo.
#   ./install.sh               user part: the service, its data and the WirePlumber rule. THE VOLUME IS SET TO 20 %
#                              FIRST: a wrong chain can send full-scale noise to the speakers. Raise it afterwards.
#   the same with --remove     removes that part
#   MODEL=macbookpro11-5 ./install.sh   which model's equalisation to install (default: this machine's, from DMI)
set -e
case "${1:-}" in ""|--remove) ;; *) echo "unknown option: $1"; sed -n '3,/^set -e/s/^#   */  /p' "$0"; exit 2 ;; esac
H=$(dirname "$(readlink -f "$0")")
if [ "$(id -u)" = 0 ]; then
  F=/etc/modprobe.d/mac-cs4208-split.conf
  if [ "${1:-}" = --remove ]; then rm -fv $F; exit 0; fi
  printf '%s\n' "# Woofers on their own PCM device (2) for mac-speakers' crossover. Needs kernel patches 0013/0014; a stock" \
    "# kernel does not know the option and ignores it." "options snd_hda_codec_cs420x split_speakers=1" > $F
  chmod 0644 $F; restorecon $F 2>/dev/null || true; echo "installed $F: effective from the next boot"; exit 0
fi
U=~/.config/systemd/user; D=~/.local/share/mac-speakers
if [ "${1:-}" = --remove ]; then
  systemctl --user disable --now mac-speakers.service 2>/dev/null || true
  rm -fv ~/.local/bin/mac-speakers $U/mac-speakers.service ~/.config/wireplumber/wireplumber.conf.d/51-mac-speakers.conf
  rm -rfv $D; systemctl --user daemon-reload; systemctl --user restart wireplumber.service
  [ ! -e /etc/modprobe.d/mac-cs4208-split.conf ] || echo "the module option is still set: without the service only the" \
    "tweeters play. Remove it with: sudo $0 --remove   (effective from the next boot)"
  exit 0
fi
M=${MODEL:-$(tr 'A-Z,' 'a-z-' < /sys/class/dmi/id/product_name)}
EQ=$H/../../models/$M/speakers-eq.json
[ -f "$EQ" ] || { echo "no speaker equalisation for model '$M' in models/: not installing (see README.md)"; exit 1; }
# labels in the session's language where a translation exists (../translations/LANG.sed), English otherwise
loc() { local t="$H/../translations/$(echo "${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}" | cut -c1-2).sed"
  mkdir -p "$(dirname "$2")"; if [ -f "$t" ]; then sed -f "$t" "$1" > "$2"; else cp "$1" "$2"; fi; chmod 0644 "$2"; }
schema() { local s=~/.local/share/glib-2.0/schemas   # the settings schema the services share (per user)
  install -D -m 0644 "$H/../../settings/io.github.byloth.mac-linux.gschema.xml" "$s/io.github.byloth.mac-linux.gschema.xml"
  glib-compile-schemas "$s"; }
pactl set-sink-volume @DEFAULT_SINK@ 20% 2>/dev/null || true      # safety first, see above
install -D -m 0755 "$H/mac-speakers" ~/.local/bin/mac-speakers
install -D -m 0644 "$EQ" $D/speakers-eq.json
install -D -m 0644 "$H/music-presets.json" $D/music-presets.json
install -D -m 0644 "$H/mac-speakers.service" $U/mac-speakers.service
loc "$H/51-mac-speakers.conf" ~/.config/wireplumber/wireplumber.conf.d/51-mac-speakers.conf
schema
systemctl --user daemon-reload
systemctl --user enable mac-speakers.service
systemctl --user stop mac-speakers.service 2>/dev/null || true
systemctl --user restart wireplumber.service      # loads the rule that hides the raw outputs
sleep 2; systemctl --user restart mac-speakers.service
# by its name and as soon as it is there: a new output starts at 100 % whatever the old one was at, and it is not
# necessarily the default one
low=0; for _ in $(seq 100); do pactl set-sink-volume mac_speakers 20% 2>/dev/null && { low=1; break; }; sleep 0.1; done
# again for three seconds: WirePlumber still gives the new output its own volume after it has appeared
for _ in 1 2 3 4 5 6; do sleep 0.5; pactl set-sink-volume mac_speakers 20% 2>/dev/null || true; done
systemctl --user --no-pager status mac-speakers.service | grep -m1 "Active:"
if [ $low = 1 ]; then echo "volume at 20 %: check the sound, then raise it"
else echo "WARNING: the output mac_speakers did not appear within 10 s; when it does, its volume may be 100 %"; fi
