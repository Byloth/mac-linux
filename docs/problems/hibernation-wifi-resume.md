# Hibernation: black screen on resume

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, systemd 262, Fedora 45 (December 2026).

## Symptom

Hibernation appears to work up to the last step. The image is written and the machine powers off. At the next
power-on the boot splash stays longer than usual (the image is being loaded), then the screen goes black and
stays black. Nothing responds; the only way out is to hold the power button. The session is lost.

A Fedora installation does not offer hibernation at all until it has somewhere to write the image, so the first
part of this page is about getting that far.

## Getting hibernation to exist

Three things are missing on a default installation of this machine.

**A place for the image.** The only swap is a compressed one in RAM (zram), which cannot hold an image across a
power-off. A swap file on the root filesystem does; with a lower priority than the zram device it stays unused
in normal operation. With 16 GiB of RAM, a 16 GiB file is enough.

::: warning Before you create it
- **The image is a copy of your memory**, passwords, keys and open documents included, and it stays in the file after the
  resume. If the root filesystem is not encrypted, whoever has the disk can read it. The machine this was developed on
  has no disk encryption, and hibernating from an encrypted root was not tested.
- This was done on an **ext4** root filesystem. Fedora Workstation installs on btrfs by default, where a swap file has
  rules of its own (no copy-on-write, no compression, no snapshots of its subvolume). That case was not tried.
:::

**An initramfs that can resume.** The early boot environment has to find the image and load it. On Fedora that
is systemd's `systemd-hibernate-resume`, which dracut only includes when it believes hibernation is in use.
Asking for the `resume` dracut module explicitly makes every initramfs built from then on include it.

**Where the image is.** No kernel parameter is needed: when it hibernates, systemd records the device and the
offset of the swap file in an EFI variable (`HibernateLocation`), and the resume service reads it at the next
boot.

`scripts/hibernate-setup.sh` does each of these as a separate, reversible step (`swapfile`, `boot`,
`boot-undo`), and prints what it changed. The step that rebuilds the initramfs keeps a copy of the old one and
refuses to run if no other installed kernel is available to fall back on.

::: tip No Secure Boot on this machine
Kernel lockdown, which blocks hibernation on machines booted with Secure Boot, does not apply: this firmware has
no Secure Boot.
:::

## What was found

### The kernel's own test modes all pass

The kernel can run a hibernation up to a chosen point and come back (`/sys/power/pm_test`). On this machine
every level passes: freezing processes, freezing and thawing every driver, the firmware's ACPI S4 preparation,
taking the other CPU cores offline, and the core devices. So does `test_resume`, which writes a real image to
the swap file and restores it at once, without powering off.

That last result is misleading in an instructive way. In `test_resume` each driver finds its device exactly as
it left it. After a real power-off it finds it in the state the firmware and the boot kernel left it in, and has
to cope with that. Only a real power cycle tests it.

### A real hibernation writes the image and never comes back

After the forced power-off, the next boot's log has the line

```
swapon: /swapfile: software suspend data detected. Rewriting the swap signature.
```

which proves that the image had been written completely: the failure is on the resume side. Nothing of the
resumed kernel ever reaches the screen or the journal, so the log cannot say where it stops.

The kernel's resume tracing (`pm_trace`), which records the device being resumed in the real-time clock, is no
help on this machine: the firmware finds the implausible date at the next power-on and resets the clock.

### Finding the driver by elimination

What could be done instead is to remove suspects. Before hibernating, the drivers of everything not needed to
keep the display and keyboard alive were unbound from their devices (the camera, Wi-Fi, Bluetooth, the two audio
controllers, the Thunderbolt controller, the management engine interface, the SMC driver). With all of them
unbound, **the image resumed**: the first working hibernation on this machine.

Halving the set from there:

| Unbound before hibernating | Result |
| --- | --- |
| all of the above | resumes |
| camera, Wi-Fi, Bluetooth | resumes |
| camera only | hangs |
| Wi-Fi only | resumes |

The hang needs the Wi-Fi driver, `brcmfmac`, to be bound when the image is taken. Nothing else is involved.

(Two earlier guesses, the discrete GPU being powered off in the image and the camera driver, were tested the same
way and were wrong.)

## Cause

`brcmfmac`'s PCIe driver handles hibernation with its suspend and resume handlers: the image is taken with the
chip's firmware told to enter its D3 substate, and on restore the driver looks at one of the chip's registers to
decide whether the chip is "still up and running" or has lost power and must be set up from scratch.

That question makes sense after a suspend. It does not after a hibernation: the machine has been powered off and
started again, and in between the chip has been in the hands of the platform firmware and of the kernel that
loaded the image. Nothing of the state the driver left is in it, whatever its registers show.

Resuming an image taken that way hangs this machine before any other device is back. **Where exactly could not
be observed**, for the reason given above; what is established is which driver it is, and that not carrying any
of the chip's state across the image cures it.

## Fix

Kernel patch `wifi: brcmfmac: pcie: take the device down for hibernation and probe it again`
(`patches/kernel/7.3.8/0032-…`).

For hibernation only, the driver now does what unbinding it does, which is the state known to resume:

- before the snapshot (`.freeze`) it takes the device down exactly as on removal;
- afterwards it probes it again, both in the kernel that writes the image (`.thaw`) and in the resumed one
  (`.restore`), which is what the resume path already did when the chip had lost its power.

The image then holds no state of the chip at all. Suspend to RAM is unchanged.

The same patch makes the suspend and resume handlers cope with a device left without driver data by a probe
that failed after a sleep, which they would otherwise dereference.

## Making it automatic

With hibernation working, suspend can turn into it after a while, so that a machine left asleep does not run its
battery down. `services/standby/mac-sleep` replaces what `systemd-suspend.service` runs:

- battery at 50 % or more when going to sleep: hibernate after 24 hours;
- below 50 %: after 3 hours;
- on external power: stay suspended.

Before each suspend it checks that hibernation can actually work (the swap file is on, dracut is configured to
include resume support, the running Wi-Fi driver has the fix) and otherwise performs a plain suspend. A kernel without the patch
is therefore never hibernated by it. It does not look inside the initramfs: a kernel whose initramfs was built before
that configuration is not recognised.

How much this has been tested: with the fix, three hibernations out of three came back, all on the same day and on
external power, the last one through this policy with the delay shortened to two minutes. The policy's real delays, on
battery, have not been observed yet.

One cosmetic consequence is handled too: GRUB hides its menu only when the previous boot was flagged as
successful, and Fedora sets that flag two minutes into a *new* session. A resumed session is not new, so the menu
would appear at the power-on after every resume; a small sleep hook sets the flag again at each wake-up.

## Check it

```sh
tests/mac-selftest.sh --only hib          # the hib-* checks: swap file, the driver fix, the standby policy
```

and, for the real thing, save your work and run `systemctl hibernate`: the machine powers off; the power button
brings the session back, locked, in about half a minute, with Wi-Fi reconnecting a few seconds later.

If it does not come back, hold the power button, boot normally, and look for the `software suspend data
detected` line: it tells whether the image had been written.
