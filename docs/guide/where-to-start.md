# Where to start

Nothing here installs everything at once, on purpose. This page is the order in which the pieces make sense,
and what each one gets you. Every step is independent of the later ones: stop wherever you like.

Verified on: MacBookPro11,5 · Fedora 45 (December 2026). On another distribution the patches and the programs
are the same; the packaging steps are yours.

::: danger Before anything
Read [Risks and disclaimer](./disclaimer). Keep the distribution's own kernel installed and bootable while you
try another one, and know how to choose it at boot (press Esc while the machine starts, for the GRUB menu).
:::

## 0. What a stock installation needs

Two things that need no patch.

**The panel on the Intel GPU.** On the model with two GPUs a fresh installation runs with the panel on the AMD
GPU and no proper driver behind it. See [The two GPUs](/problems/two-gpus#the-panel-is-on-the-wrong-gpu);
[`services/gpu-prefs`](https://github.com/Byloth/mac-linux/tree/main/services/gpu-prefs) sets the firmware's
preference, effective from the next boot.

**The kernel command line** used throughout this site:

```
acpi_osi=! acpi_osi=Darwin radeon.si_support=0 amdgpu.si_support=1 amdgpu.dc=1
```

On Fedora, first on the default boot entry only, so that the others stay as they are:

```sh
sudo grubby --update-kernel=DEFAULT \
    --args='acpi_osi=! acpi_osi=Darwin radeon.si_support=0 amdgpu.si_support=1 amdgpu.dc=1'
```

Restart. Once that has booted, the same command with `ALL` in place of `DEFAULT` covers the other kernels and the ones
installed later. To undo: the same command with `--remove-args`.

The first two parameters make the firmware treat the system as it treats macOS, which several fixes rely on. Current
kernels already do this by themselves on Apple hardware; the parameters only make it explicit. The others are for the
AMD GPU.

## 1. The kernel

Almost everything depends on it: suspend and resume, both GPUs, idle power, the Thunderbolt controller, the
audio codec, Wi-Fi and Bluetooth, hibernation, the charge limit.

[Build it](./build/kernel), or on Fedora install the prebuilt one from the COPR project named there. Boot it
and run the [self-test](#check) on what the kernel alone provides:
`sudo tests/mac-selftest.sh --only log,kernel,gfx,tb,smc,bat,wifi,bt`. Two `gfx` checks (`gfx-fbc`, `gfx-fb-8bpc`) also
need the patched mutter of step 5; the other groups belong to the later steps.

## 2. Configuration files

[`config/`](https://github.com/Byloth/mac-linux/tree/main/config): udev rules and initramfs options, each
explained in its first lines and in the table of that directory's README. The udev rules are safe to add one
by one. The `dracut` files change the initramfs: read the caution there.

## 3. Sound

- [`services/speakers`](https://github.com/Byloth/mac-linux/tree/main/services/speakers), with the module
  option its README gives. **Lower the volume first.** See [Speakers and headphones](/problems/speakers).
- [`services/microphone`](https://github.com/Byloth/mac-linux/tree/main/services/microphone). See
  [Internal microphone](/problems/microphone).
- [`services/hdmi-audio`](https://github.com/Byloth/mac-linux/tree/main/services/hdmi-audio) if you use
  external displays.

The equalisation and calibration data are those of the MacBookPro11,5. On another model the structure applies
and the numbers do not.

## 4. Camera

[`drivers/facetimehd`](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd), built by DKMS for
each kernel, plus the firmware and calibration file that you extract from Apple's software (the driver's README says
how). See
[Camera](/problems/camera).

## 5. The desktop

Only if you use GNOME. In this order:

1. [`settings/`](https://github.com/Byloth/mac-linux/tree/main/settings): the settings schema the rest shares.
2. The services you want from [`services/`](https://github.com/Byloth/mac-linux/tree/main/services) and the
   [extensions](https://github.com/Byloth/mac-linux/tree/main/gnome-shell-extensions): automatic brightness,
   keyboard backlight, power profile per power source, and so on.
3. The [patched GNOME packages](./build/gnome): mutter (also needed for [idle power](/problems/idle-power)),
   GNOME Shell, GNOME Settings, TuneD, malcontent.

[GNOME fixes and additions](/problems/desktop) says what each one is for.

## 6. Hibernation

Needs the kernel of step 1, a swap file and an initramfs that can resume:
[Hibernation](/problems/hibernation-wifi-resume) and
[`scripts/hibernate-setup.sh`](https://github.com/Byloth/mac-linux/tree/main/scripts). Then, if you want a
suspended laptop to hibernate by itself after a while,
[`services/standby`](https://github.com/Byloth/mac-linux/tree/main/services/standby).

## 7. The boot picture

Cosmetic: [the splash theme](https://github.com/Byloth/mac-linux/tree/main/boot/plymouth-theme) and the rest
of [Boot picture and backlight](/problems/boot-picture-backlight).

## Check {#check}

```sh
tests/mac-selftest.sh              # as your user
sudo tests/mac-selftest.sh         # adds the checks that need root
sudo tests/mac-selftest.sh --suspend   # also one suspend and resume, timed by the clock
```

Each line is one check, with the patch or service it belongs to; `--list` shows the groups and `--only` runs
some of them. A failure on a model other than the MacBookPro11,5 may only mean "not this model".

## Undoing

Each service's README ends with how to remove it. A kernel is undone by booting another one. The configuration
files are undone by deleting them (and, for the `dracut` ones, rebuilding the initramfs).
