# Kernel patches for Linux 7.3.8

Base: `v7.3.8` of the stable tree. They also apply on top of Fedora's `kernel-7.3.8-300.fc45` source (which is
7.3.8 plus Fedora's own patch), and to 7.3.9. They do not apply to 7.3.10 (patch `0003`, and the scheduler in `extras/`).

Verified on: MacBookPro11,5.

| # | Subject | Other author |
| --- | --- | --- |
| [`0001`](0001-drm-client-reset-color-management-when-restoring-the.patch) | drm/client: reset color management when restoring the display |  |
| [`0002`](0002-drm-i915-gt-preserve-the-BIOS-swizzle-setting-from-t.patch) | drm/i915/gt: preserve the BIOS swizzle setting from the start on gen6/7 |  |
| [`0003`](0003-drm-amdgpu-support-the-Apple-gmux-dual-GPU-power-swi.patch) | drm/amdgpu: support the Apple gmux dual-GPU power switch on SI |  |
| [`0004`](0004-drm-amd-display-require-an-AUX-answer-to-detect-eDP-.patch) | drm/amd/display: require an AUX answer to detect eDP behind Apple gmux |  |
| [`0005`](0005-ALSA-hda-intel-keep-the-dGPU-HDMI-audio-off-across-s.patch) | ALSA: hda/intel: keep the dGPU HDMI audio off across system sleep |  |
| [`0006`](0006-platform-x86-apple-gmux-MacBookPro11-5-fixes.patch) | platform/x86: apple-gmux: MacBookPro11,5 fixes |  |
| [`0007`](0007-wifi-brcmfmac-pcie-reload-the-firmware-if-it-crashed.patch) | wifi: brcmfmac: pcie: reload the firmware if it crashed during suspend |  |
| [`0008`](0008-Bluetooth-btusb-reset-Apple-Broadcom-controllers-on-.patch) | Bluetooth: btusb: reset Apple Broadcom controllers on command timeout |  |
| [`0009`](0009-x86-smpboot-do-not-delay-the-AP-cache-setup-on-resum.patch) | x86/smpboot: do not delay the AP cache setup on resume on MacBookPro11,5 |  |
| [`0010`](0010-efivarfs-on-resume-remove-only-the-variables-that-ar.patch) | efivarfs: on resume, remove only the variables that are gone |  |
| [`0011`](0011-Bluetooth-btusb-hand-Apple-Broadcom-controllers-back.patch) | Bluetooth: btusb: hand Apple Broadcom controllers back in HID emulation mode at shutdown |  |
| [`0012`](0012-platform-x86-apple-gmux-switch-the-panel-to-the-inte.patch) | platform/x86: apple-gmux: switch the panel to the integrated GPU at boot |  |
| [`0013`](0013-ALSA-hda-cs420x-optional-separate-PCM-for-the-second.patch) | ALSA: hda/cs420x: optional separate PCM for the second MacBookPro11,x speaker pair | Igor Chicherin |
| [`0014`](0014-ALSA-hda-cs420x-use-the-MacBookPro11-fixup-for-the-M.patch) | ALSA: hda/cs420x: use the MacBookPro11 fixup for the MacBookPro11,4/11,5 |  |
| [`0015`](0015-drm-amdgpu-keep-an-Apple-gmux-discrete-GPU-that-driv.patch) | drm/amdgpu: keep an Apple gmux discrete GPU that drives the panel powered |  |
| [`0016`](0016-drm-i915-use-four-DDI-A-lanes-for-eDP-when-no-VGA-po.patch) | drm/i915: use four DDI A lanes for eDP when no VGA port shares them |  |
| [`0017`](0017-ACPI-battery-add-acpi_-prefix-to-the-battery-hook-AP.patch) | ACPI: battery: add acpi_ prefix to the battery hook API | Jordan Brough |
| [`0018`](0018-ACPI-battery-add-unified-battery-hook-mechanism.patch) | ACPI: battery: add unified battery hook mechanism | Jordan Brough |
| [`0019`](0019-hwmon-applesmc-add-charge_control_end_threshold-supp.patch) | hwmon: (applesmc) add charge_control_end_threshold support | Jordan Brough |
| [`0020`](0020-wifi-brcmfmac-Improve-D3-substate-entering-timeout-h.patch) | wifi: brcmfmac: Improve D3 substate entering timeout handling | Sebastian Reichel |
| [`0021`](0021-wifi-brcmfmac-pcie-let-Apple-s-ACPI-power-the-module.patch) | wifi: brcmfmac: pcie: let Apple's ACPI power the module off across sleep |  |
| [`0022`](0022-Bluetooth-btusb-send-a-standard-request-to-Apple-Bro.patch) | Bluetooth: btusb: send a standard request to Apple Broadcom controllers before the first HCI command |  |
| [`0023`](0023-ftrace-do-not-walk-the-module-symbol-table-for-every.patch) | ftrace: do not walk the module symbol table for every record when a module is loaded |  |
| [`0024`](0024-drm-amd-display-do-not-power-sequence-an-eDP-panel-t.patch) | drm/amd/display: do not power-sequence an eDP panel that is muxed to another GPU |  |
| [`0025`](0025-drm-amdgpu-turn-the-outputs-of-an-Apple-gmux-discret.patch) | drm/amdgpu: turn the outputs of an Apple gmux discrete GPU off at the last close |  |
| [`0026`](0026-drm-i915-fbdev-discard-the-image-inherited-from-the-.patch) | drm/i915/fbdev: discard the image inherited from the BIOS once userspace has had the display |  |
| [`0027`](0027-hwmon-applesmc-clear-the-SMC-s-latched-wake-events-o.patch) | hwmon: applesmc: clear the SMC's latched wake events on resume |  |
| [`0028`](0028-drm-i915-fbc-enable-FBC-by-default-on-the-Haswell-Ma.patch) | drm/i915/fbc: enable FBC by default on the Haswell MacBookPro11,4/11,5 |  |
| [`0029`](0029-PCI-power-the-Thunderbolt-controller-of-Macs-down-at.patch) | PCI: power the Thunderbolt controller of Macs down at run time |  |
| [`0030`](0030-thunderbolt-runtime-suspend-the-host-controller-of-M.patch) | thunderbolt: runtime suspend the host controller of Macs that can power it down |  |
| [`0031`](0031-ALSA-hda-cs420x-headset-microphone-and-buttons-on-th.patch) | ALSA: hda/cs420x: headset microphone and buttons on the MacBookPro11,4/11,5 |  |
| [`0032`](0032-wifi-brcmfmac-pcie-take-the-device-down-for-hibernat.patch) | wifi: brcmfmac: pcie: take the device down for hibernation and probe it again |  |
| [`0033`](0033-ALSA-hda-cs420x-no-thump-when-the-codec-wakes-up-on-.patch) | ALSA: hda/cs420x: no thump when the codec wakes up on the MacBookPro11,4/11,5 |  |

Five patches are other people's work (`0013`, `0017`–`0020`), carried here because this machine needs them; their
authorship and sign-offs are kept as they were posted. `0017` and `0018` are in mainline since after 7.4, `0020` is in
7.4. Until 23 December 2026 `0017`–`0019` were published here under the wrong author's name.

Areas, roughly: `0001`–`0004`, `0012`, `0015`, `0016`, `0024`–`0026`, `0028` graphics (the discrete GPU behind
the graphics switch, the panel link, framebuffer compression); `0005`, `0013`, `0014`, `0031`, `0033` audio; `0006` the
graphics switch and the backlight; `0007`, `0020`, `0021`, `0032` Wi-Fi; `0008`, `0011`, `0022` Bluetooth; `0009`,
`0010`, `0027` suspend and resume; `0017`–`0019` battery; `0023` tracing; `0029`, `0030` Thunderbolt.

## Extras

[`extras/`](extras) holds what the author's own kernel build adds on top and that has nothing to do with the
hardware (a scheduler patch). It is optional; see its README.
