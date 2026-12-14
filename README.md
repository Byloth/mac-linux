# Linux on Intel Macs (2013–2015)

What it takes to make Linux behave properly on Intel Macs of the 2013–2015 generation (the ones without a T2
chip): each problem, its cause and the fix, as kernel patches, drivers and small services, with instructions to
build all of it yourself.

It starts with the **MacBook Pro 15" Mid 2015 (`MacBookPro11,5`)**: Haswell, Iris Pro + Radeon R9 M370X, CS4208
audio, BCM43602 Wi-Fi, Thunderbolt 2, FaceTime HD camera. Developed on Fedora with GNOME; the kernel patches and
drivers do not depend on the distribution.

**Documentation: https://byloth.github.io/macbookpro11-5-linux/**

> [!CAUTION]
> This project changes the kernel, the boot path, firmware-controlled power switches and drivers of specific
> machines. It comes with **no warranty of any kind**; you act at your own risk. Keep a bootable fallback and
> backups, and read [Risks and disclaimer](https://byloth.github.io/macbookpro11-5-linux/guide/disclaimer) before running
> anything. Each fix was tested only on the models the documentation lists for it.

## What is here

| Directory | Contents |
| --- | --- |
| `patches/` | Patches against named upstream versions: the kernel, mutter, GNOME Shell, GNOME Settings |
| `packaging/` | Scripts that turn a distribution's source package plus the patches into a new source package (Fedora) |
| `drivers/` | Out-of-tree drivers (the FaceTime HD camera) |
| `services/` | Programs that run in the user's session or as system hooks |
| `config/` | Static configuration: udev rules, initramfs options, package exclusions |
| `gnome-shell-extensions/` | Small GNOME Shell extensions that go with the services |
| `settings/` | The GSettings schema the services share |
| `scripts/` | Scripts that do one job each; every service also has its own `install.sh`. Nothing installs "everything" |
| `models/` | Data that belongs to one model only |
| `tests/` | A self-test, feature by feature |
| `docs/` | The documentation site (VitePress) |

The repository is being filled in: the documentation site lists what is published so far and the
[roadmap](https://byloth.github.io/macbookpro11-5-linux/roadmap) says what comes next.

## What is not here

Nothing of Apple's: no firmware, no binaries, no tables copied from the machine. Where a fix needs a file that
only your own Mac can provide, the documentation explains how to obtain it from your own installation.

## How this was made

By the machine's owner working with Claude, an AI model made by Anthropic; commits say so with a
`Co-Authored-By` trailer. See
[How this was made](https://byloth.github.io/macbookpro11-5-linux/guide/how-this-was-made).

## Building the documentation

```sh
bun install
bun run docs:dev      # local preview
bun run docs:build    # static site in docs/.vitepress/dist
```

## Licences

- Patches follow the licence of the project they modify (the kernel: GPL-2.0).
- Our own programs and scripts: GPL-2.0-or-later (see `LICENSE`), stated in each file.
- Documentation (`docs/`): Creative Commons Attribution-ShareAlike 4.0 International (see `docs/LICENSE.md`).

Not affiliated with, endorsed by or supported by Apple, the Fedora Project or Red Hat.
