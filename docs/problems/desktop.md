# The desktop: GNOME fixes and additions

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · GNOME 51 on Fedora 45 (December 2026).

This page collects what was changed in the desktop itself. Some of it fixes faults, two of them in GNOME for
everybody; some of it adds things that this kind of machine is expected to have. Each item says which it is.

The patches are in [`patches/`](https://github.com/Byloth/mac-linux/tree/main/patches) for mutter, GNOME
Shell, GNOME Settings, malcontent and TuneD; the programs in
[`services/`](https://github.com/Byloth/mac-linux/tree/main/services) and
[`gnome-shell-extensions/`](https://github.com/Byloth/mac-linux/tree/main/gnome-shell-extensions). Every row
that the patches add to GNOME Settings stays hidden unless the service it talks to is installed.

## Faults

### The lock screen without a password field

**Symptom.** After waking the machine from sleep by pressing Return, the lock screen shows the user's name
and no field to type the password in. Going back to the clock and forward again brings it back.

**Cause.** A bug in GNOME Shell, not specific to any hardware. The key that wakes the screen is delivered to
the newly created password prompt as an empty answer, before the prompt has been told which authentication
methods exist. The prompt keeps it as an "answer given in advance" and, while it holds one, refuses to select
a method, including the initial selection of the default one. The password question then never reaches it.

**Fix.** GNOME Shell patches `0001` (refuse only while an answer that was actually asked for is being
verified) and `0002` (an error on the same path, when there is no earlier method to fall back to).

### Wallpaper dark or washed out for two hours a day

**Symptom.** With a day and night wallpaper, during the morning and evening transitions the desktop turned
dark or washed out instead of cross-fading.

**Cause.** A bug in mutter, not specific to any hardware: when blending two images, a short-circuited `||`
skipped drawing the first image whenever the second had an alpha channel. Fedora's default wallpaper of that
release did.

**Fix.** mutter patch `0002`.

### Two-finger scrolling is far too fast

**Symptom.** On this trackpad two-finger scrolling covers far more distance than on macOS, and GNOME has no
setting for it.

**Fix.** mutter patch `0001` adds a scroll speed and a pinch speed, applied where the compositor receives the
touchpad's events; GNOME Settings patch `0004` adds the two sliders under Mouse & Touchpad. They take effect
at once. An earlier version did this with a plugin for the input library, which could only read its settings
at login.

### Others

- **"Performance mode temporarily disabled due to high operating temperature"** in power-saver mode: see
  [Battery and power profiles](./battery-power-profiles).
- **The compositor's 10-bit framebuffer** that keeps the processor from idling: see [Idle power](./idle-power).

## Additions

### Hibernate in the menus

GNOME has no "Hibernate" entry anywhere. GNOME Shell patch `0003` adds one next to Suspend in the power menu,
in the search and on the login screen, shown only when the system says it can hibernate. Making hibernation
itself work is [another page](./hibernation-wifi-resume).

### Sleep like a laptop

[`services/standby`](https://github.com/Byloth/mac-linux/tree/main/services/standby): on battery, a suspended
machine hibernates by itself after a while (a day if the battery is above half, three hours below), so that a
laptop left closed for a week does not come back empty. Never on mains.

### Brightness

- **Automatic brightness that learns**
  ([`services/auto-brightness`](https://github.com/Byloth/mac-linux/tree/main/services/auto-brightness)): the
  panel follows the ambient light in slow ramps, and when you correct it, it remembers the correction for that
  light. It replaces GNOME's own, and needs the backlight scale of
  [kernel patch `0006`](./boot-picture-backlight#brightness). GNOME Settings patches `0001` and `0002` put its
  switch and a "forget what you learned" button under Displays.
- **Keyboard backlight**
  ([`services/keyboard-backlight`](https://github.com/Byloth/mac-linux/tree/main/services/keyboard-backlight)):
  as macOS drives it, with one difference. It gets brighter with the room's light, goes out in bright light,
  and what you set with the keys is kept relative to the light; and it goes out and comes back together with
  the screen's dimming, where macOS uses a fixed 30 seconds. A first version, written before
  macOS had been measured, did the opposite (full in the dark, fading as the room got brighter).

### Sound

- The **speakers' equaliser** in Settings (patch `0006`): see [Speakers](./speakers).
- **Sound follows the display you chose it for**
  ([`services/audio-memory`](https://github.com/Byloth/mac-linux/tree/main/services/audio-memory)): for each
  external display it remembers whether you sent the sound there or kept it on the computer.

### Battery

GNOME Settings patches `0003`, `0007` and `0011`, with
[`services/energy`](https://github.com/Byloth/mac-linux/tree/main/services/energy): the battery's charge
cycles and health, and a Battery Usage page with the charge over time and which applications the energy went
to. Screen time per application under Wellbeing (patch `0008`) uses the `app-usage` extension and the
malcontent patch.

### Appearance

[`services/daylight`](https://github.com/Byloth/mac-linux/tree/main/services/daylight): the day and night
wallpaper and the dark style follow the real sunrise and sunset. GNOME Settings patches `0009` and `0010`.

### Windows and displays

The `window-memory` extension remembers where each window was for every arrangement of displays, and puts
them back when that arrangement returns. The `dgpu-indicator` extension shows when the discrete GPU is powered
and what is using it.

### Italian

The interface strings that these patches and services add are translated into Italian (GNOME Settings patch
`0005`, [`services/translations`](https://github.com/Byloth/mac-linux/tree/main/services/translations)).
Everything else is in English only.

## Building the packages

See [Build: GNOME components](/guide/build/gnome).
