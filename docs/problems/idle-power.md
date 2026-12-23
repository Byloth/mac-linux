# Idle power: 15 W where macOS draws 9

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, Fedora 45, GNOME 51 (December
2026).

**Symptom.** On battery, with an idle desktop, the discrete GPU off and nothing plugged in, the machine drew
about 15 W. macOS on the same machine, measured in the same conditions, draws 9.0 W.

Two independent causes account for all of it, about 3 W each:

| Cause | Effect on the processor | Fix |
| --- | --- | --- |
| [Framebuffer compression off](#framebuffer-compression) | the package never sleeps deeper than C2 while the panel is lit | kernel patch `0028`, mutter patch `0003` |
| [Thunderbolt controller always powered](#the-thunderbolt-controller) | then never deeper than C3 | kernel patches `0029`, `0030` |

| | Package C-state when idle, panel on | Package power | At the battery |
| --- | --- | --- | --- |
| Before | 88 % in C2 | 5.4 W | 15.0 W |
| With framebuffer compression | 92 % in C3 | 4.0 W | 11.7 W |
| With the Thunderbolt controller off as well | 86 % in C6 | 2.9 W | 8.0 to 9.7 W |
| macOS | 78 to 83 % in C6 | 2.5 to 2.9 W | 9.0 W |

The battery figures were taken at different panel brightness (8.0 W at about a third, 9.7 W at above half), so
compare the package columns, which do not depend on it. Battery life in hours was not measured.

## How it was found, and a wrong conclusion

The first audit showed where to look: the cores were asleep 96 % of the time, the Intel GPU was in its
low-power state, and yet the processor **package** sat in C2, its shallowest idle state, drawing 5.4 W for
doing nothing.

Switching things off one at a time on the same boot found only one that mattered: with the **display off** the
package went straight to C6. Something about a lit panel held it in C2.

The explanation that followed was wrong, and was written down as final. The Intel driver's watermarks, the
figures that say how long the display can run on its buffer while the rest sleeps, cannot reach their deepest
level at this resolution: the buffer is too small for 2880x1800. A test at a lower resolution seemed to confirm
it. Conclusion recorded that night: a hardware limit of this processor with this panel, nothing to fix.

A week later macOS was measured on the same machine: package C6 for 80 % of the time with the same panel lit
at the same resolution. The "hardware limit" was withdrawn. The 8 to 10 W that had been assumed for macOS
until then had itself never been measured, only estimated from the rated battery life.

## Framebuffer compression

**Cause.** With framebuffer compression (FBC) active the display engine reads a compressed copy of an
unchanging picture. On this machine the package does not leave C2 with the panel on unless FBC is compressing.
Proven by a test program that put a still picture on an empty console with FBC on and off, same boot: C2 for
92 % of the time without, C3 for 91 % with, 3 W less at the battery. The watermarks were identical in both
cases, which disposed of the earlier theory, and forcing the deepest watermark level on top changed nothing.

Why the processor needs FBC to leave C2 was not established; only that it does.

Three things kept FBC off, and each had to be found:

- **The driver's default.** The Intel driver enables FBC by default from the following processor generation
  on; on this one only on request.
- **The framebuffer's format.** On this generation FBC handles 8-bit-per-colour formats only. The GNOME
  compositor prefers a 10-bit framebuffer whenever the hardware offers one, also for a panel that is driven at
  8 bits anyway, as this one is.
- **The buffer's layout.** FBC here also needs a tiled buffer, which Fedora's text console does not use: the
  first test, done on the console, showed nothing for that reason.

**Fix.**

- Kernel patch `0028` (`drm/i915/fbc: enable FBC by default on the Haswell MacBookPro11,4/11,5`), for the
  MacBookPro11,4 and 11,5. `i915.enable_fbc=0` still turns it off. (Without the patch, `i915.enable_fbc=1` on
  the kernel command line does the same.)
- mutter patch `0003` (`onscreen/native: Use an 8 bpc framebuffer for outputs…`): the compositor reads from
  the display's identification how many bits per colour it takes, and uses an 8-bit framebuffer when that is
  8 or fewer. Displays that declare more, or nothing, are treated as before.

Both are needed: the kernel patch alone leaves FBC enabled and refusing the compositor's format.

## The Thunderbolt controller

**Cause.** With FBC on, the package stopped at C3. On the same boot, cutting the power of the Thunderbolt
controller moved it to C6 (84 % of the time) and 4 W came off the battery figure; restoring the power moved it
back. The controller sits behind a port of the processor itself, and as long as it has power the package goes
no deeper. Removing its devices from the kernel without cutting the power changes nothing.

The same test had been done a week earlier and had shown only 2 W and no change of state, so the controller
was set aside as "one cost among others": FBC was off then, and the C2 ceiling hid the effect.

Linux never powers this controller off. The firmware offers a way to do it, specific to Apple and older than
the standard mechanisms, and the kernel uses it for no controller of this generation; the Thunderbolt driver
has runtime power management for USB4 controllers only.

**Fix.** Two kernel patches, based on the approach of Lukas Wunner's "Runtime PM for Thunderbolt on Macs"
series of 2016 and 2017, which was not merged.

- `0029` (`PCI: power the Thunderbolt controller of Macs down at…`): when the controller's bridge is suspended
  at run time, the firmware's method cuts its power; a side-band line then tells the kernel when something is
  plugged in, and the controller is powered back.
- `0030` (`thunderbolt: runtime suspend the host controller of Macs…`): lets the driver suspend this
  controller when nothing is connected.

The controller is off some 19 seconds after boot and stays off. Verified with a Thunderbolt Ethernet adapter:
plugged in with the controller off, the controller powers up by itself and the adapter is a working network
interface about a second later; 18 seconds after it is unplugged the controller is off again.

Three things went wrong on the way and are worth knowing if you work on this:

- **A display on a Mini DisplayPort socket went black when the controller powered off**, and plugging one in
  with the controller off was noticed by nothing. The first conclusion, that such a display needs the
  controller powered, was wrong. Linux was putting the socket's own circuits to sleep along with the
  controller; left awake (they keep their power), they pass a DisplayPort signal through and report the plug
  by themselves. With patch `0030` a display is detected, lit and carries sound with the Thunderbolt
  controller off throughout. This differs from macOS, which keeps the controller powered while any cable is
  plugged.
- **The controller came back on at once, every time.** The line that signals a plug also moves when the power
  is cut, and the first version took that for a plug. The kernel now acts only when the controller is down and
  the line asks for it.
- **Powering on took nine seconds.** The firmware's method takes a delay as its second argument, and with
  anything but zero its own timeout expires and it cycles the power five times.

**System sleep.** The controller is powered for the duration of every suspend and hibernation. An early
experiment that cut its power before a suspend left a machine that would not wake, apparently because the
firmware's resume waits for it; that was one observation and was not repeated. It costs nothing measurable:
asleep, the whole machine draws about 0.57 W.

Not tested: a display with a native DisplayPort input (the tests used DisplayPort-to-HDMI cables), daisy
chains, plugging in during system sleep, and any Mac other than the MacBookPro11,5. The code applies to other
Macs with a Thunderbolt 1 or 2 controller and the same firmware methods.

## What is left

With the display, Wi-Fi and Thunderbolt all off the machine still drew about 6 W, never broken down further.
Known contributors that could not be improved: the SSD's controller does not support link power management,
and the card reader, the management engine interface and the internal keyboard and trackpad never suspend. The
panel and its backlight cost about 5 W at half brightness. The package never reaches C7.

## Check it

```sh
sudo tests/mac-selftest.sh --only gfx,tb,pkg
```

checks that FBC is active on an 8-bit framebuffer, that the Thunderbolt controller powers down, and that the
package spends at least half of an idle 20 seconds in C6 with the panel on. By hand, as root:

```sh
head -1 /sys/kernel/debug/dri/0000:00:02.0/i915_fbc_status      # FBC enabled
cat /sys/bus/pci/devices/0000:06:00.0/power_state                # D3cold
turbostat --quiet --show Pkg%pc2,Pkg%pc3,Pkg%pc6,PkgWatt -i 20 -n 1
```
