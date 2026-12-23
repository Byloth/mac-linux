# Suspend and resume

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, Fedora 45 (December 2026).

Suspend to RAM is where this machine fails first on Linux, and in several unrelated ways at once. This page
goes through them in the order they were met:

| Symptom | Cause | Fix |
| --- | --- | --- |
| [Black screen after resume](#black-screen-after-resume) | no driver was driving the panel | the panel on the Intel GPU (kernel patch `0012`) |
| [Resume takes 6 to 45 seconds](#resume-takes-6-to-45-seconds) | the other CPU cores come back with their caches off | kernel patch `0009` |
| [Two seconds lost on the SSD](#two-seconds-lost-on-the-ssd) | firmware power methods run for nothing | a udev rule |
| [The machine wakes by itself after 3 seconds](#the-machine-wakes-by-itself) | a wake event latched in the SMC that nobody clears | kernel patch `0027` |
| [Wi-Fi dead after resume](#wi-fi-dead-after-resume) | the chip's firmware crashes entering sleep | kernel patches `0021`, `0007`, `0020` |
| [The discrete GPU around sleep](#the-discrete-gpu-around-sleep) | three separate defects | kernel patches `0003`, `0005`, `0006` |
| [Smaller things](#smaller-things) | | `0010`, the camera driver, `0029` |

All of it concerns the deep sleep state (`mem_sleep` = `deep`, ACPI S3). The machine is booted with
`acpi_osi=! acpi_osi=Darwin` on the kernel command line: the firmware's tables then behave as they do for the
original system, which matters for three of the problems below. (Current kernels do this by themselves on Apple
hardware; the parameters make it explicit.)

Hibernation is a [separate page](./hibernation-wifi-resume).

## Black screen after resume

**Symptom.** After a resume the system is alive (a remote session continues, Wi-Fi is up) but the panel stays
black, with the backlight reported as on.

**What was found.** On a stock installation the firmware starts with the panel connected to the AMD GPU, and no
kernel graphics driver was bound to that GPU; the picture came from the firmware's own framebuffer. The log of a
suspend showed it entering and leaving cleanly with no graphics driver taking part: nobody reprograms the
display at resume. Two earlier guesses, the panel link not being retrained and the backlight, were ruled out by
that log.

**Fix.** The panel belongs on the Intel GPU, which has a proper driver and is the one meant for everyday use.
The kernel now moves it there at boot when the firmware started on the other one (kernel patch `0012`), and a
small service keeps the firmware starting on the Intel GPU in the first place
([`services/gpu-prefs`](https://github.com/Byloth/mac-linux/tree/main/services/gpu-prefs)). With the panel on
the Intel GPU the picture is back a quarter of a second after the end of the resume.

## Resume takes 6 to 45 seconds

**Symptom.** Between opening the lid (or pressing a key) and the picture there are many seconds with no sign of
life, not even the keyboard backlight. Timed by hand: thirty seconds at worst, ten to sixteen usually. The
original system on the same hardware wakes at once.

**What was found.** This took a week, most of it on wrong tracks that are worth listing because each looked
convincing:

- *The discrete GPU.* The delay was the same with it powered off.
- *The firmware treating Linux differently.* Without `acpi_osi=Darwin` the resume was slower, not faster.
- *The timer used for testing.* Wake-ups scheduled through the real-time clock arrive about twenty seconds late
  on this machine, **on the original system too**, while lid and keyboard are instant there. So the early
  measurements, all made with a timer, were inflated; but timed by hand with lid and keyboard, Linux was still
  ten to fifteen seconds late.
- *The SMC.* Before-and-after dumps of its keys, and imitating what the original system writes to it around
  sleep, changed nothing beyond the variation between runs.
- *The camera, the Thunderbolt driver, USB wake sources.* No effect, or worse.
- *The firmware's own resume script.* A timestamp comparison seemed to show the processor powered on fifteen
  seconds before the kernel resumed, which sent the investigation into decoding the firmware's S3 script. The
  comparison was wrong: it measured against the moment user space came back, not the kernel.

The kernel's own timestamps settled it. The low-level resume completes a few tenths of a second after the
processor powers on. The time goes in **"Enabling non-boot CPUs"**: the seven secondary threads come up one at a
time and each takes between 0.6 and 6 seconds, except the sibling of the boot core, which takes 8 milliseconds.
At boot the same seven start in 11 ms. A trace of the bring-up steps showed every step on a secondary CPU to be
uniformly slow: the processor itself was running very slowly, not stuck in one place.

**Cause.** On resume the kernel postpones the cache configuration (MTRR and PAT) of the secondary CPUs until all
of them are online, on the assumption that the firmware has already programmed it. This firmware has not, so
each of those cores executes **with its caches effectively disabled** during its whole bring-up. The boot
core's sibling is the exception because it shares the physical registers of the core the firmware did program.

Proven by changing only that: with the postponement disabled, the seven CPUs came up in 67 ms in all, instead
of 9 to 17 seconds.

**Fix.** Kernel patch `0009` (`x86/smpboot: do not delay the AP cache setup on resume on MacBookPro11,5`): on
this model each CPU sets up its cache configuration as soon as it comes online, as the kernel already does when
a CPU is hot-plugged. The kernel side of a resume now takes about 0.6 s.

## Two seconds lost on the SSD

**Symptom.** With the processors fixed, about three seconds remained between the last CPU coming up and the
end of the resume.

**What was found.** Per-device timing showed the PCI port of the internal SSD taking 0.92 s at suspend and
1.07 s at resume.

**Cause.** Linux puts that port into its lowest power state for the suspend, and so runs the firmware's power
methods for it: one disables the link, cuts the disk's power and waits 900 ms; the other powers it back, waits
and retrains the link. In S3 the disk loses power anyway, so all of that is for nothing.

**Fix.** A udev rule
([`config/udev/90-mac-ssd-no-d3cold.rules`](https://github.com/Byloth/mac-linux/tree/main/config)) tells the
kernel not to use that power state for the SSD; the port then stays as it is across suspend and the methods are
not run. Measured after: 21 microseconds and 0.4 milliseconds, the disk back normally.

## The machine wakes by itself

**Symptom.** A suspend started from the menu or by the idle timer ends by itself after two or three seconds,
every time. A suspend started by closing the lid holds. Resetting the SMC cures it for a while. Together this
looks random, and for weeks it was blamed on other things.

**What was found.** The wrong tracks first:

- *An alarm left behind by the original system.* The first episodes followed sessions in it, and an SMC reset
  cured them, so the rule became "reset the SMC after using it". A controlled test later showed a session in
  the original system does not bring the fault back; the reset had simply cleared the real cause.
- *The television.* It reproduced twice with a TV attached going to "no signal", then also without the TV.
- *The charger, the keyboard backlight, a cold boot.* Each excluded by a test.
- *Who asks for the suspend.* It seemed to happen only from the menu. The journal showed otherwise: what
  matters is whether **the lid is open** when the machine goes to sleep.

The wake counters pointed at the embedded controller's wake line, and nothing on the lines Linux itself arms.
Then the sequence was caught in the act: suspend by closing the lid, open it (wake), suspend from the menu,
and the machine woke five seconds later.

The firmware's tables explain it. The SMC **latches** the event that woke the machine (lid opened, power
adapter inserted, power button, …) in a few bytes of the embedded controller. On wake, the firmware clears
those bytes itself, but only for an operating system that does not identify as the original one; for that one
it leaves the job to the system. Linux identifies as it on Apple hardware, and nothing in Linux does the job.

So after any wake by opening the lid, "woke by lid open" stays latched. The lid is a wake source, so every
suspend arms it; and from then on the SMC ends any sleep that is entered with the lid already open.

**Cause, proven.** In the faulty state the latch read "lid opened". Writing zeros to those bytes by hand made a
menu suspend with the lid open hold until woken by the user.

**Fix.** Kernel patch `0027` (`hwmon: applesmc: clear the SMC's latched wake events on resume`) clears them at
every resume and when the driver loads, on the MacBookPro11,4 and 11,5 and only when the firmware is in the
mode that leaves it to the system.

It was verified once with the sequence above (lid closed, opened, suspend from the menu: slept until woken)
and there has been no self-wake since; that is less testing than the other fixes on this page have had.

## Wi-Fi dead after resume

**Symptom.** After a resume the Wi-Fi card is there but sees no networks; the log fills with
`brcmf_msgbuf_query_dcmd: Timeout on response for query command`. Unloading and reloading the driver brings it
back.

**What was found.** The obvious remedy, a hook that reloads the driver around every sleep, worked for three
weeks, and turned out to be causing the failure it cured.

Reading the firmware's own console out of the chip showed it: a firmware loaded at power-on **survives** a
suspend by itself. A firmware loaded again later, after the driver has reset the chip, takes a fault at the
moment it is told to enter its sleep state, and stays dead. The driver does not notice, takes the "chip still
running" path at resume, and every request times out. Each reload therefore set up the next failure.

Why that second copy of the firmware faults was not found: it reads one of the chip's own configuration
registers at that moment and the read aborts, for a reason that is not visible from the host. One attempted
fix on that theory, restoring the register after the reset, made every suspend fail and was dropped.

The firmware's tables showed another way. They can cut the chip's power during sleep and restore it on wake,
and do so for the original system, which therefore never relies on the chip surviving a sleep: it gets a fresh
firmware at every wake. They only do it once the driver has asked for it through a method of the device, which
Linux's driver never called.

Getting there cost six forced power-offs in one afternoon: with the power-cut enabled the machine froze at
every suspend. The culprit was the project's own earlier patch, which read the chip's memory first thing at
resume; on a chip fresh from power-on that read freezes the whole machine within seconds. It was reordered so
that the memory is only read when the chip has kept its power.

**Fix.** Three kernel patches:

- `0021` (`wifi: brcmfmac: pcie: let Apple's ACPI power the module off across sleep`): the driver asks for the
  power cut when it loads, withdraws the request when it unloads, and tells the firmware before each sleep
  whether wake-on-WLAN is wanted. The chip comes back from every sleep powered off and on, and the driver's
  existing path sets it up from scratch in about two thirds of a second.
- `0007` (`…reload the firmware if it crashed during suspend`): if the chip did keep its power but its firmware
  crashed, the driver sees the crash flag and reloads it instead of talking to a dead firmware.
- `0020`: an upstream change by Sebastian Reichel, from a later kernel, so that a missing acknowledgment from
  the firmware no longer aborts the suspend.

Verified over nine suspends out of nine on the test kernel, and in every suspend since: the interface is back
and answering five to six seconds after wake.

A small safety net exists for one case seen once in a deliberately harsh test, a firmware that hung without
setting its crash flag ([`services/wifi-check`](https://github.com/Byloth/mac-linux/tree/main/services/wifi-check)).
In ordinary use it has never had to act.

::: tip A trap in testing
Suspending with `rtcwake -m mem`, or through the kernel's `pm_test` stages, bypasses parts of what a real
suspend does and broke the Wi-Fi in ways ordinary use does not. Judge Wi-Fi after sleep with real suspends.
:::

## The discrete GPU around sleep

The AMD GPU is powered off most of the time. Three things about it went wrong at suspend; they belong with the
rest of the graphics work and are only summarised here.

- **The driver could not survive losing power.** After any power loss the card's own start-up code moves the
  video memory to a different address than the one the firmware had set, and the driver never wrote the address
  back; it also reset the chip at a point of the suspend where that breaks the resume. Kernel patch `0003`.
- **A suspend with the GPU off broke the next suspend with it on.** The kernel saved the configuration of the
  GPU's HDMI audio function while it had no power, all ones, and wrote that back later, leaving it with an
  impossible setting that corrupted the GPU's bus traffic. The first diagnosis blamed the firmware; it was
  Linux. With the GPU under ordinary runtime power management the kernel now skips a powered-off GPU at suspend
  altogether.
- **The GPU was powered on at every suspend.** Its HDMI audio function's child devices cannot be skipped by the
  suspend machinery, so they dragged the audio controller, and through it the GPU, awake at each suspend and
  resume: half a second on the way down and a second and a half on the way up. Kernel patch `0005` lets them stay off. Device suspend and resume then
  take about a tenth of a second each.

## Smaller things

- **A firmware variable removed and recreated at every resume.** After a resume the kernel re-reads the list of
  firmware variables and dropped any entry whose size query failed; this firmware answers that query with an
  error for one variable that exists but cannot be read. Kernel patch `0010` drops an entry only when the
  firmware says it is gone.
- **The camera** was torn down and set up again at every suspend by its driver, which cost five seconds of
  resume and made applications lose it. The [driver fork](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd)
  powers it only while it is in use, so at suspend there is normally nothing to do.
- **The Thunderbolt controller must be powered when the firmware resumes.** Cutting its power before a suspend
  left a machine that never woke. The patch that powers it off at idle (`0029`) therefore powers it back for
  the duration of a system sleep. Asleep with the lid closed, the machine drew about 0.57 W, some 15 % of the
  battery per day, in the one measurement made (3.7 hours on battery).

## Not explained

Four times in early November a suspend never came back, with the journal ending at the moment of entry. No
pattern was found in what preceded them and they did not reproduce in twenty test cycles. The one suspect is
the memory read described under Wi-Fi, which is no longer reached; none has happened since (42 logged
suspends between 12 November and 19 December, all resumed), which is not proof.

Why a wake scheduled through the real-time clock is twenty seconds late, on both systems, was never looked
into. It only affects tests.

## Check it

```sh
sudo tests/mac-selftest.sh --suspend
```

One suspend and resume of the kernel (through `rtcwake`, which skips systemd and its hooks), then: the cycle came back in time, Wi-Fi and Bluetooth are up, the discrete GPU is
asleep again, the log is clean. If only the Wi-Fi check fails, repeat with a real suspend from the menu before drawing
conclusions. To see where the time of a resume goes on your machine:

```sh
journalctl -k -b -o short-monotonic | grep -E "suspend entry|Enabling non-boot|CPU[0-9]+ is up|suspend exit"
```

With the fix in, the seven "is up" lines are a few milliseconds apart.
