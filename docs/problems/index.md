# Problems and fixes

One page per area. Each gives the symptom, what was found (wrong turns included), the cause, the fix and a way
to check it on your own machine. Everything was verified on the machines named at the top of each page, and
only there.

| Area | Page | What it covers | Fix lives in |
| --- | --- | --- | --- |
| Sleep | [Suspend and resume](./suspend-resume) | black screen, resume taking up to 45 s, waking by itself, Wi-Fi dead after resume | kernel patches, a udev rule |
| Sleep | [Hibernation](./hibernation-wifi-resume) | black screen on resume | kernel patch, initramfs, a sleep hook |
| Graphics | [The two GPUs](./two-gpus) | panel on the wrong GPU; the AMD GPU that cannot be powered back on, or off by itself | kernel patches, a service |
| Graphics | [External displays](./external-displays) | not noticed, not used by GNOME, last picture kept at logout | kernel patches, udev rules, a service |
| Graphics | [Boot picture and backlight](./boot-picture-backlight) | splash in text mode, distorted or tinted logo, brightness scale | kernel patches, configuration |
| Power | [Idle power](./idle-power) | 15 W at idle where macOS draws 9: framebuffer compression, the Thunderbolt controller | kernel patches, a mutter patch |
| Power | [Battery and power profiles](./battery-power-profiles) | charge limit, a false overheating notice, a profile per power source | kernel patches, a TuneD patch, a service |
| Sound | [Speakers and headphones](./speakers) | thin sound, volume curve, a thump at the start, clicks, headphones | kernel patches, a service |
| Sound | [Internal microphone](./microphone) | clipping, noise, a thump at the start of a recording | a service, a kernel patch |
| Sound | [Headset](./headset) | microphone and buttons of a headset not recognised | kernel patch |
| Camera | [Camera](./camera) | frozen picture, always powered, orange tint, dark in room light (partly open) | the driver fork |
| Radios | [Wi-Fi](./wifi) | overview; the problems are around sleep | kernel patches |
| Radios | [Bluetooth](./bluetooth) | missing after one boot in five | kernel patches |
| Desktop | [GNOME fixes and additions](./desktop) | lock screen without a password field, scrolling speed, hibernate in the menus, and what was added | patches to GNOME, services, extensions |

## What is still open

- [A display connected at power-on](./external-displays#display-connected-at-power-on): the boot picture is
  wrong.
- [The camera is darker than under macOS in ordinary indoor light](./camera#still-darker-in-ordinary-indoor-light).
- [Four suspends that never came back](./suspend-resume#not-explained) in November, cause not established,
  not seen since.
- Occasional short [clicks at play or pause](./speakers#thump-clicks-and-noise), and a small click that remains
  at the start of a recording.

Planned work is on the [roadmap](/roadmap).

## Prior art

Where someone else's work is used it is named on the page and in the patch itself: Igor Chicherin's speaker
patch, the `facetimehd` driver, Lukas Wunner's Thunderbolt series, the Omarchy kernel's battery patches,
Sebastian Reichel's upstream Wi-Fi change. A systematic survey of other reports and workarounds for each
problem has not been done yet; where a page has no such section, that is why.
