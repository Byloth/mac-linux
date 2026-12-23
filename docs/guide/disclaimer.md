# Risks and disclaimer

::: danger No warranty
Everything in this project is provided **as is, without warranty of any kind**, express or implied. You are
solely responsible for what you do to your machine. The authors accept no liability for data loss, for a system
that no longer boots, or for damage to hardware.
:::

## What can go wrong

- **A system that does not boot.** Several fixes change the kernel, the initramfs or the boot loader's
  environment. Before any of them, make sure another boot entry that you know works is present and untouched,
  and that you know how to select it.
- **Lost work.** Suspend and hibernation are, by nature, tested by making them fail. Save before you try.
- **Memory written to disk.** Hibernation stores the contents of the RAM in the swap file: open documents, passwords,
  keys. Without disk encryption they can be read by anyone who has the machine.
- **Late security updates.** Patched packages replace the distribution's own, and a security fix reaches you only once
  they have been rebuilt. See [Keeping them](./build/#keeping-them).
- **Corrupted files with VT-d address translation on.** Do not boot these machines with `intel_iommu=on`, and check
  distributions whose kernel turns it on by default (`CONFIG_INTEL_IOMMU_DEFAULT_ON=y`): owners of a MacBookPro11,4
  and 11,5 report write errors and damaged files on the internal SSD, and a frozen discrete GPU
  ([1](https://github.com/pop-os/linux/issues/478), [2](https://github.com/omacom/omarchy/issues/14160)). Fedora
  leaves it off; when it is off, `ls /sys/kernel/iommu_groups` prints nothing.
- **Hardware driven differently.** Some fixes switch power rails through the firmware's own methods (the
  discrete GPU, the Thunderbolt controller, the Wi-Fi module), change codec registers, or raise what the
  speakers are asked to do. They follow what the machine's original system does, as far as that could be
  established, but they were verified on a single unit.
- **Regressions with new versions.** A patch that applies cleanly to a new kernel is not thereby correct for it.

## Scope

- Each fix was developed and tested on the models listed under [Supported models](/models/), one unit of each,
  with Fedora and GNOME. Other distributions will need the build steps adapted.
- A model that is merely similar to a supported one is untested: assume nothing applies without checking.
- Macs with a T2 chip and Apple Silicon Macs are out of scope.

## Working rules worth keeping

These are the rules the work itself followed, and they are good ones to adopt:

1. One change at a time, and a way back for each.
2. A working boot entry is never touched.
3. Know what a command run as root does before running it.
4. If the data contradict the theory, the theory goes.

## Trademarks

Apple, Mac, MacBook Pro, macOS, FaceTime and Thunderbolt are trademarks of their respective owners. This project
is not affiliated with, endorsed by or supported by Apple, the Fedora Project or Red Hat.
