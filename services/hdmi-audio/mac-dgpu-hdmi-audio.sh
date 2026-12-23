#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# MacBookPro11,5: the AMD dGPU HDMI audio function (0000:01:00.1)
# is exposed only while an external display is connected to the dGPU (HDMI or Thunderbolt/DP).
# Without a display, PipeWire opens the HDMI channels at the start of every session (GDM's too) to
# probe profiles, which powers up the dGPU for ~15 s; GNOME may also crash at that moment (known
# libgvc bug). Run by udev (91-mac-dgpu-hdmi-audio.rules) on every dGPU event: checks whether an
# external display is connected (only while the dGPU is already on, so it is never woken up) and
# binds or unbinds snd_hda_intel accordingly.
A=0000:01:00.1
D=/sys/bus/pci/drivers/snd_hda_intel
[ -e /sys/bus/pci/devices/$A ] || exit 0
want=0
# dGPU off (runtime suspended): no external display can be connected, because amdgpu does not
# runtime-suspend while a display is connected. Nothing is read, so the dGPU is not woken up.
# dGPU on: the sysfs "status" reflects the last probe (on the unplug event it still says
# "connected"), so request a fresh detection of the external connectors.
if [ "$(cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status 2>/dev/null)" = active ]; then
  for c in /sys/bus/pci/devices/0000:01:00.0/drm/card*/card*-*; do
    case "$c" in *-eDP-*) continue ;; esac
    echo detect > "$c/status" 2>/dev/null
    [ "$(cat "$c/status" 2>/dev/null)" = connected ] && want=1
  done
fi
if [ -e /sys/bus/pci/devices/$A/driver ]; then bound=1; else bound=0; fi
if [ $want = 1 ] && [ $bound = 0 ]; then
  echo $A > $D/bind 2>/dev/null && logger -t mac-dgpu-hdmi-audio "external display on dGPU: HDMI audio enabled"
elif [ $want = 0 ] && [ $bound = 1 ]; then
  echo $A > $D/unbind 2>/dev/null && logger -t mac-dgpu-hdmi-audio "no external display on dGPU: HDMI audio removed"
fi
# with no driver the audio function must be allowed to runtime-suspend, otherwise (audio -> GPU
# device link) it would keep the dGPU awake
if [ ! -e /sys/bus/pci/devices/$A/driver ]; then
  echo auto > /sys/bus/pci/devices/$A/power/control
fi
exit 0
