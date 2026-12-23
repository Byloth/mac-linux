#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# MacBookPro11,5 systemd-sleep hook: check the Wi-Fi firmware 8 s after each resume (mac-wifi-check).
[ "$1" = post ] || exit 0
systemd-run --quiet --no-block --on-active=8s --unit=mac-wifi-check /usr/local/libexec/mac-wifi-check >/dev/null 2>&1
exit 0
