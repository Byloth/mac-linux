# Building it yourself

You should not have to trust anyone's binaries to use this work, least of all a kernel. Everything that runs on
the machine this was developed on can be rebuilt from two things: the distribution's own sources and the
patches in this repository. This section shows how.

## What there is to build

| Component | Needed for | How it is delivered here |
| --- | --- | --- |
| Kernel | almost everything | [`patches/kernel`](https://github.com/Byloth/mac-linux/tree/main/patches/kernel), 33 patches |
| mutter | touchpad speeds, framebuffer compression on the panel | 3 patches |
| GNOME Shell | "Hibernate" in the menus, a lock-screen fix | 3 patches |
| GNOME Settings | the rows for brightness, speakers, battery, appearance | 11 patches |
| malcontent | screen time per application | 1 patch |
| TuneD | a false "performance degraded" notice | 1 patch |
| Camera driver | the camera | [`drivers/facetimehd`](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd), built by DKMS |
| Services, extensions, configuration | speakers, microphone, brightness, standby, … | plain files, each with an `install.sh` |

Only the first six are compiled packages. You can stop after the kernel: it carries the fixes that matter most
(suspend, graphics, power, audio codec, Wi-Fi, Thunderbolt), and the rest is independent of it.

## Three ways, from the most general

**Any distribution: apply the patches and build as your distribution does.** The kernel patches are ordinary
`git format-patch` files against the upstream tag, and apply with `git am`. How to build and install a kernel is
your distribution's business; nothing here is specific to one. This route has not been tested by us outside
Fedora.

**Fedora: build the same packages locally.** One script per package produces a source package from Fedora's own
plus the patches; you then build it with the standard tools. See [the kernel](./kernel) and
[the GNOME packages](./gnome).

**Fedora: build them in your own COPR project.** The same source packages, uploaded to a build service under
your own account. It is how the prebuilt packages are made, and it costs no time on your machine.

## What the prebuilt packages are

The [COPR project `byloth/mac-linux`](https://copr.fedorainfracloud.org/coprs/byloth/mac-linux/) holds the
author's builds, made with exactly the scripts described here, for the Fedora release he runs. They are a
convenience. If you use them you are trusting the author and the build service; the point of this section is
that you do not need to.

One thing to know about them: **the prebuilt kernel is not only "Fedora plus the fixes"**. It is also built with
Clang and link-time optimisation, for Haswell and later processors, with a different scheduler (BORE) and full
preemption. Those are the author's desktop preferences, they are disclosed in the
[kernel page](./kernel#two-forms), and the kernel script can leave all of them out.

## Before you start

- Fedora, with `rpm-build`, `dnf5-plugins` (for `dnf builddep` and `dnf download`) and `git`.
- A clone of the repository.
- Free disk space: a kernel build needs tens of gigabytes; the other packages are small.
- For anything that replaces the kernel: another kernel entry that you know works, left installed.

```sh
sudo dnf install rpm-build dnf5-plugins git
git clone https://github.com/Byloth/mac-linux.git
```

## Keeping them

Fedora will offer its own newer builds of the same packages, without the patches. The file
[`config/dnf/90-mac-no-fedora-kernel.repo`](https://github.com/Byloth/mac-linux/tree/main/config) excludes
them, which also means: when Fedora moves to a new version, you rebuild first, then update. A patch that no
longer applies to the new version stops the script; that is the signal that the patch set needs work, and the
repository's patch directories are per version for that reason.

::: warning Security updates wait too
With that file in place your system no longer receives Fedora's fixes for the kernel, mutter, GNOME Shell, GNOME
Settings and TuneD, security fixes included, until patched packages of the new version exist. The prebuilt ones are
made by one person and can lag by days or weeks. Neither GNOME Software nor `dnf check-upgrade` shows what is being
held back; this does:

```sh
dnf advisory list --security
```

To go back to Fedora's packages, delete the file, disable the COPR repository if you enabled it, and run
`sudo dnf distro-sync`. malcontent is not in the file: a newer Fedora build of it replaces the patched one.
:::
