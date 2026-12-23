#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# MacBookPro11,5 systemd-sleep hook.
# GRUB hides its menu only when the previous boot was flagged successful, and clears the flag at every start.
# Fedora sets it two minutes into a new session; a session resumed from hibernation is not a new one, so after
# a resume the flag stays clear and the menu shows up at the next power-on. Set it again after every resume.
[ "$1" = post ] || exit 0
/usr/sbin/grub2-set-bootflag boot_success >/dev/null 2>&1
exit 0
