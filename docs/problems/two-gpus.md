# The two GPUs

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, Fedora 45 (December 2026).

The 15-inch model with discrete graphics has an Intel Iris Pro and an AMD Radeon R9 M370X, and a switch between
them, the *gmux*, that Linux drives through the `apple-gmux` driver. The switch decides which GPU the internal
panel is connected to and whether the AMD one has power. The HDMI socket and the two Mini DisplayPort sockets
are wired to the AMD GPU only.

What one wants from this is simple: the panel on the Intel GPU, the AMD GPU powered off until a program or an
external display needs it, and back off afterwards. On a stock kernel none of the three holds.

| Symptom | Cause | Fix |
| --- | --- | --- |
| [The panel is on the wrong GPU](#the-panel-is-on-the-wrong-gpu) | the firmware's choice, undone by every session in the original system | kernel patch `0012`, a service |
| [Black panel once it is moved to Intel](#black-panel-once-it-is-moved-to-intel) | the Intel driver allows the panel two lanes out of four | kernel patch `0016` |
| [The AMD GPU cannot be powered back on](#the-amd-gpu-cannot-be-powered-back-on) | nothing waits for it; then its video memory has moved | kernel patches `0006`, `0003` |
| [It never powers off by itself](#it-never-powers-off-by-itself) | the driver only does that with AMD's own switch | kernel patches `0003`, `0005`, `0006` |
| [Noise and a second lost at every wake-up](#noise-and-a-second-lost-at-every-wake-up) | the AMD driver believes the panel is its own | kernel patches `0004`, `0024` |
| [A hang when the AMD GPU does drive the panel](#a-hang-when-the-amd-gpu-does-drive-the-panel) | the new power management switched it off | kernel patch `0015` |

What happens to the AMD GPU around suspend is on the [suspend page](./suspend-resume#the-discrete-gpu-around-sleep);
external displays have [their own page](./external-displays).

## Boot parameters

The machine boots with these on the kernel command line:

```
acpi_osi=! acpi_osi=Darwin radeon.si_support=0 amdgpu.si_support=1 amdgpu.dc=1
```

The last three give the AMD GPU to the `amdgpu` driver with its current display code, which is what all the
patches here are written for; recent kernels already prefer `amdgpu` for this family of cards, the parameters
make it explicit. The older `radeon` driver was the first route tried and was abandoned: it has the same
power-on problem described below and resumes more slowly.

No boot manager trick is needed to make the Intel GPU visible: the kernel's EFI stub already asks the firmware
for it on this model.

## The panel is on the wrong GPU

**Symptom.** On a fresh installation the picture comes from the firmware's framebuffer on the AMD GPU; the
Intel driver reports `failed to retrieve link info, disabling eDP`, there is no graphical boot splash, the AMD
GPU is on all the time and the screen stays [black after a suspend](./suspend-resume#black-screen-after-resume).

**Cause.** The firmware decides at power-on which GPU gets the panel, from a variable in its non-volatile
memory, `gpu-power-prefs`. Without the variable it chooses the AMD GPU. The variable is absent on a machine
that has only run the original system, it is removed by every session in that system, even a one-minute one,
and by an NVRAM reset.

**Fix, in two layers.**

- Kernel patch `0012` (`platform/x86: apple-gmux: switch the panel to the integrated GPU at boot`): if the
  switch is found on the AMD GPU when the driver loads, it moves the panel to the Intel one and makes that the
  default graphics device. The order is safe because both GPU drivers already wait for the switch driver. It
  can be turned off with `apple_gmux.boot_igd=0`.
- [`services/gpu-prefs`](https://github.com/Byloth/mac-linux/tree/main/services/gpu-prefs) writes the variable
  again whenever it is missing, so that from the following boot the firmware itself starts on the Intel GPU and
  the boot picture is right from the first frame.

Verified on a real return from the original system: the kernel logs `panel switched from the discrete GPU
(firmware booted on it)` at 1.2 s, the panel lights on the Intel GPU, the AMD one goes to sleep, no second
reboot.

::: details Two things that looked like this and were not
The log line `efivarfs: removing variable gpu-power-prefs-…` at every resume suggested that the firmware
deletes the variable during sleep. It does not: that was the kernel's own list of variables being rebuilt, see
[kernel patch `0010`](./suspend-resume#smaller-things).

An early helper that powered the AMD GPU off at boot once powered off the **Intel** one instead, because the
panel happened to be on the AMD GPU that boot and the kernel's switch powers off "the one not in use".
:::

## Black panel once it is moved to Intel

**Symptom.** The first time patch `0012` did its job for real, the system came up normally with a black
screen: `panel switched from the discrete GPU`, then `Cannot find any crtc or sizes`.

**What was found.** A boot with graphics debugging showed the switch itself working: the Intel driver could
talk to the panel and read its identification. It then rejected the panel's only mode, 2880x1800, as needing
too high a clock, and was left with no mode at all. A first guess about the driver's maximum pixel clock was
wrong (same value in a good boot).

**Cause.** On this processor generation the port that drives the internal panel has four lanes only if a bit
says so, and only a firmware that lit the panel through the Intel GPU sets that bit; otherwise two of the lanes
are assumed to belong to a VGA output. This firmware lit the panel through the AMD GPU, so the bit is clear,
the driver allows two lanes, and two lanes cannot carry 2880x1800 at 60 Hz. The driver already forces the bit
on two later processor generations, for the same reason; this machine has no VGA output at all.

**Fix.** Kernel patch `0016` (`drm/i915: use four DDI A lanes for eDP when no VGA port shares them`). With it:
`Forcing DDI_A_4_LANES for port A`, link trained on four lanes, picture.

## The AMD GPU cannot be powered back on

Powering the AMD GPU off through the kernel's switch worked from the start. Powering it back on did not, for
two unrelated reasons that had to be peeled apart.

**First symptom.** `Unable to change power state from D3cold to D0, device inaccessible`, then
`atombios stuck in loop for more than 20secs`, then a driver that never recovers; reboot needed.

**Cause.** The switch driver turns the power on and returns; the kernel calls the GPU driver immediately. An
experiment that powered the GPU on directly and watched the bus showed the link coming up 66 ms later and the
device answering at 73 ms; and the kernel's own power-on sequence makes the device vanish once more for some
20 ms. The driver touches it in that window, its configuration is not restored, and everything after that
fails. On these machines there is no ACPI power resource that would make the kernel wait: the switch is the
power supply.

**Fix.** In kernel patch `0006`, the switch driver waits until the GPU answers on the bus (typically 18 ms,
one second at most) before returning.

**Second symptom.** With the wait in place the old `radeon` driver worked, and `amdgpu` failed differently:
`ring gfx test failed (-110)`, and a hang at the next power-off.

**What was found.** The driver's first assumption to check was that it skips re-initialising a card that lost
power; a trace showed that it does re-initialise it, successfully. Reading the card's registers after the
failure and comparing them with a working boot showed everything identical except one: the address at which
the card places its video memory.

**Cause.** The driver reads that address once at boot and deliberately never writes it. On a PC that is fine,
because the card's own start-up code always puts the memory in the same place. On this Mac the firmware puts
it at one address at power-on, and the card's start-up code, run again by the driver after a power loss, puts
it at another. The driver then feeds the card commands at addresses that no longer exist. `radeon` always
writes the register, which is why it worked.

**Fix.** In kernel patch `0003`: when the register does not hold what the driver expects, write it back. The
log says `VRAM moved (…), restoring`. Ten power cycles out of ten, about half a second off and a second and a
half on at that time, with OpenGL and Vulkan working on the AMD GPU.

Since Linux 7.3.4 the driver itself resets the card when it is loaded on a Mac that has the video memory at address 0,
so both addresses agree from the start and the message no longer appears. The patch keeps the check as a safety net.

## It never powers off by itself

**Symptom.** `amdgpu` reports `Runtime PM not available`. The GPU had to be powered off by hand, or by a
script at boot, and woken by hand.

**Cause.** The driver enables its power-saving mode for hybrid laptops only when it finds AMD's own ACPI
interface for the switch. Apple's switch is a different thing, already known to the driver but only for manual
switching.

**Fix.** Kernel patch `0003` (`drm/amdgpu: support the Apple gmux dual-GPU power switch on SI`) makes the driver
treat a gmux machine as a hybrid one: the GPU is suspended when nothing uses it and the switch cuts its power;
any use powers it back. The internal panel's connector does not count as "a display is connected", since the
panel reports itself on both GPUs.

With that, at rest both the GPU and its HDMI audio function are off. A program started on it has it ready in
about a second, and five seconds after the last use it is off again. GNOME sees it as the discrete GPU, so
"Launch using Discrete Graphics Card" appears in the applications' menus.

Getting system suspend right with a GPU that may be off took another four rounds, each a small defect in how
the pieces report their state to the kernel's sleep code: they are in patches `0003`, `0005` and `0006` and in
their descriptions. Two are worth knowing about because they bite anyone who experiments:

- **Reading the GPU's PCI configuration powers it on.** A diagnostic hook that ran `lspci`-like reads at every
  suspend was itself the reason the GPU woke at every suspend.
- **Reading its temperature or clock every second keeps it awake**, while reading its memory statistics does
  not. The [indicator extension](https://github.com/Byloth/mac-linux/tree/main/gnome-shell-extensions) is
  written around that: it never wakes the GPU.

One side effect in the initramfs: rebuilding it with a patched audio driver installed pulled that driver in,
where it starts before the audio codecs' drivers and gives up, leaving the machine with no sound at all.
[`config/dracut/92-mac-no-hda-initramfs.conf`](https://github.com/Byloth/mac-linux/tree/main/config) keeps it
out.

## Noise and a second lost at every wake-up

**Symptom.** At boot and at each power-on of the AMD GPU the log filled with `EDID err: 2, on connector:
eDP-2`, a dozen and a half `Adding stream … failed with err 28`, and GNOME's `Failed to create KMS output: No
modes available`. Each wake-up of the GPU took 2.3 to 2.4 s.

**Cause.** The AMD display code treats an internal panel as always present. Here the panel is connected to the
other GPU: nothing answers, yet the driver creates a "connected" display without identification, and the
console and the compositor try to use it. A function trace of a wake-up showed where the time went: 0.94 s out
of 2.3 on that connector, half a second of it waiting for a panel power sequence, the rest in sixteen
identification attempts that each time out.

**Fix.**

- Kernel patch `0004` (`drm/amd/display: require an AUX answer to detect eDP…`): on a gmux machine, a panel
  that does not answer is not connected.
- Kernel patch `0024` (`drm/amd/display: do not power-sequence an eDP panel that is muxed to another GPU`): one
  probe, no power sequencing. The wake-up went from 2.43 s to 1.07 s and the driver's start at boot from 1.95 s
  to 1.01 s.
- In patch `0003`, no console on the AMD GPU while the panel is elsewhere, which also stops the console from
  grabbing an external display before the desktop does.

Not tested: switching the panel to the AMD GPU while the system runs. Nothing here uses it.

## A hang when the AMD GPU does drive the panel

**Symptom.** On a boot where the panel was still on the AMD GPU (before patch `0012` worked), the screen went
dead a few minutes after the screen lock, and the following suspend never came back.

**Cause.** The project's own power management, above: with the screen locked and blanked nothing was "in use",
so the GPU that was driving the panel was suspended and powered off, then woken every minute by the lock
screen's clock, nineteen times, until the panel's link no longer came up.

**Fix.** Kernel patch `0015` (`drm/amdgpu: keep an Apple gmux discrete GPU that drives the panel powered`).

This case is established from the log of that one incident; with patches `0012` and `0016` the panel is not on
the AMD GPU any more, and the fix has not been exercised since. A suspend with the panel on the AMD GPU has
never been tested.

## Check it

```sh
tests/mac-selftest.sh --only gfx
```

By hand: `cat /sys/kernel/debug/vgaswitcheroo/switch` (as root) shows the Intel GPU active and the AMD one
`DynOff` at rest; `DRI_PRIME=1 glxinfo -B` names the Radeon, and a few seconds later the switch file reads
`DynOff` again.
