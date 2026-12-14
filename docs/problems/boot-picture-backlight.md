# Boot picture and backlight

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, Fedora 45, GNOME 51 (December
2026).

None of this stops the machine from working. It is what the screen shows between the power button and the
desktop, and back: the firmware's logo, the hand-over to the kernel's graphics driver, the boot splash, the
login screen, and the brightness of the panel through all of it.

| Symptom | Cause | Fix |
| --- | --- | --- |
| [Text instead of the boot splash](#text-instead-of-the-boot-splash) | the AMD driver in the initramfs | two dracut files |
| [The logo breaks into bands for half a second](#the-logo-breaks-into-bands) | a memory-layout bit decided too early | kernel patch `0002` |
| [The logo turns orange at shutdown](#the-logo-turns-orange-at-shutdown) | night light's colour correction left on | kernel patch `0001` |
| [The logo reappears at logout](#the-logo-reappears-at-logout) | the firmware's picture kept in a console buffer | kernel patch `0026` |
| [The splash theme](#the-splash-theme) | Macs have no logo table for Fedora's theme to use | a theme built by a script |
| [Brightness: jump at boot, crowded slider](#brightness) | three programs setting it; a linear scale | kernel patch `0006`, configuration |
| [Five seconds with nothing loading](#five-seconds-with-nothing-loading) | symbol look-ups while a large module loads | kernel patch `0023` |

## Text instead of the boot splash

**Symptom.** A distorted firmware logo, no graphical splash, then three dots on a grey screen: the splash in
its text fallback, eight seconds into the boot.

**What was found.** The splash program's debug log: it starts at 1.4 s and waits for a graphics device. The
Intel driver is ready at about 2.5 s, but the initramfs's device manager is busy with the AMD driver, which
takes six seconds to initialise there; the Intel device's event is not processed in time and the splash gives
up on graphics.

**Fix.** [`config/dracut/90-mac-no-dgpu.conf`](https://github.com/Byloth/mac-linux/tree/main/config) keeps the
AMD and Radeon drivers out of the initramfs; the installed system loads them later. The initramfs also shrinks
from 84 to 46 MB.

Then the Intel driver itself came late, because it waits for the graphics-switch driver.
[`config/dracut/91-mac-early-i915.conf`](https://github.com/Byloth/mac-linux/tree/main/config) loads that one
early. Forcing the Intel driver as well was tried and made things worse: a forced load blocks, and the splash
started later.

One setting of the splash program matters too: Fedora's default lets it start on the firmware's plain
framebuffer and move to the real driver afterwards, which on this panel gives a striped picture first and a
change of scale after. Setting `UseSimpledrmNoLuks=0` in the `[Daemon]` section of `/etc/plymouth/plymouthd.conf`
makes it wait for the real driver.

## The logo breaks into bands

**Symptom.** For about half a second, between the Intel driver taking over the display and the splash's first
frame, the firmware's logo breaks into horizontal bands with pieces shifted sideways.

**What was found.** Starting the splash earlier only shortened it. Booting without the splash showed the same
distortion, so it is the kernel's doing. The driver's log said it was re-using the firmware's picture without
changing the mode, as intended. A theory that the picture's memory was not contiguous was checked against the
graphics address table and refuted.

**Cause.** The shift was 16 pixels on alternate rows, the signature of a particular way of interleaving
graphics memory ("bit-6 swizzling") being switched on under a picture written without it. The driver has a
provision for exactly this, to keep the firmware's setting while its picture is on screen, but it decides
whether to use interleaving **before** it looks at whether a firmware picture exists.

**Fix.** Kernel patch `0002` (`drm/i915/gt: preserve the BIOS swizzle setting…`): look at the display plane
at the moment of that decision. The logo stays intact from the firmware to the splash.

## The logo turns orange at shutdown

**Symptom.** With GNOME's night light on, the logo shown at shutdown and reboot is tinted orange.

**Cause.** When the desktop lets go of the display the kernel restores its own console configuration, planes
and mode, but leaves the colour correction tables as the last user set them.

**Fix.** Kernel patch `0001` (`drm/client: reset color management when restoring the display`). This one is
in the graphics core, built into the kernel, and was the original reason for building a kernel at all rather
than carrying patched modules.

## The logo reappears at logout

**Symptom.** In the second between the end of a session and the login screen the panel showed the firmware's
logo alone on black. Only sometimes, which made it look like a side effect of something else, and for a while
it was blamed on patch `0025`.

**Cause.** The kernel console's buffer on the Intel GPU is the firmware's own picture, inherited at boot for a
seamless hand-over, and it is what gets shown whenever nothing else owns the display. It stays there until
something clears it: a suspend and resume does, which is why the logo appeared at a logout right after boot
and not later in the day.

**Fix.** Kernel patch `0026` (`drm/i915/fbdev: discard the image inherited from the firmware…`) clears it
once, the first time a program that owned the display closes it. Boot is unchanged; from then on the gap is
plain black.

## The splash theme

The picture itself, the firmware's logo kept in place with a spinner below it, is a Plymouth theme. It is
[generated on your machine](https://github.com/Byloth/mac-linux/tree/main/boot/plymouth-theme) by a script: no
image is distributed, and the firmware's logo is yours to supply. Its README has the three settings in
`/etc/plymouth/plymouthd.conf` that go with it.

## Brightness

**The jump at boot.** Three things set the panel's brightness in turn: the firmware, from its own stored
value; systemd's save-and-restore service, four seconds into the boot, in the middle of the splash; the login
screen, which has automatic brightness on by default. The arrangement used here is the simplest: the
firmware's value holds until login, then the desktop takes over.

- the restore service is masked for this device:
  `sudo systemctl mask systemd-backlight@backlight:gmux_backlight.service`;
- [`config/udev/99-zz-mac-gmux-backlight.rules`](https://github.com/Byloth/mac-linux/tree/main/config) stops
  the journal message that the masking otherwise causes at every brightness change;
- [`config/gdm/96-mac-no-ambient`](https://github.com/Byloth/mac-linux/tree/main/config) turns automatic
  brightness off on the login screen.

**The scale.** The backlight register is linear in light, and a slider that is linear in light is useless:
the lower half of what the eye perceives is squeezed into the first few steps. The original system maps its
slider to the register through a curve specific to the panel. Kernel patch `0006` gives the backlight device
that curve on this model (the 17 points were sampled on this machine, and reproduce the 77 levels measured
there to within 0.2 %), declares the scale as non-linear so that the desktop does not apply a curve of its
own, and turns the panel off at the bottom of the slider as the original system does. The module parameter
`perceptual=0` gives the linear scale back.

One step of that is assumed and not measured: that the top of the curve corresponds to the top of the
register.

Automatic brightness from the light sensor is a [separate service](https://github.com/Byloth/mac-linux/tree/main/services/auto-brightness).

## Five seconds with nothing loading

**Symptom.** Every boot had a gap of about five seconds in which no kernel module finished loading. Services that
need a module (mounting a FAT partition, for one) waited, and the first diagnosis blamed one of them.

**Cause.** While a module loads, the function tracer looks up each of the module's traceable functions in the
module's symbol table, one linear search per function. For the AMD driver that is 17 thousand functions
against 83 thousand symbols, done while holding the lock that every other module load needs.

**Fix.** Kernel patch `0023` (`ftrace: do not walk the module symbol table for every…`). The AMD driver's load
went from 5.2 s to 1.0 s. Nothing in it is specific to this model.

## Check it

Reboot with night light on and watch: logo intact, splash, login screen, no change of brightness until the
desktop; at shutdown a logo of the right colour. For the scale:

```sh
cat /sys/class/backlight/gmux_backlight/{scale,max_brightness}   # non-linear, 1024
cat /sys/module/apple_gmux/parameters/perceptual                 # Y
```
