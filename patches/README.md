# Patches

Each directory holds the patches for one upstream project, under the version they apply to. They are plain
`git format-patch` files: the commit message of each explains what it changes and why, and the
[documentation site](https://byloth.github.io/mac-linux/) has a page per problem with the full story.

| Directory | Applies to |
| --- | --- |
| [`kernel/7.3.8`](kernel/7.3.8) | Linux 7.3.8 (the stable tree, or Fedora's `kernel-7.3.8-300.fc45` source) |
| [`mutter/51.1`](mutter/51.1) | mutter 51.1 |
| [`gnome-shell/51`](gnome-shell/51) | GNOME Shell 51.1 and 51.2 |
| [`gnome-control-center/51.1`](gnome-control-center/51.1) | GNOME Settings 51.1 |
| [`malcontent/0.14.0`](malcontent/0.14.0) | malcontent 0.14.0 |
| [`tuned/2.29.0`](tuned/2.29.0) | TuneD 2.29.0 |

## Applying a set

In a git checkout of the upstream project at the stated version:

```sh
git am /path/to/patches/<project>/<version>/*.patch
```

or, on an unpacked source tree without git, one by one in order:

```sh
for p in /path/to/patches/<project>/<version>/*.patch; do patch -p1 -F0 < "$p" || break; done
```

`-F0` matters: with its default tolerance `patch` can put a hunk into the wrong function of a newer version, and the
result compiles.

The patches of a set are meant to be applied all together, in order: later ones build on earlier ones.
Most patches that depend on the machine check for it at run time (DMI name, a device's subsystem ID, an ACPI method).
Some of the kernel's only check for Apple's graphics switch: do not run that kernel on a Mac with a T2 chip and an AMD
GPU (see [Supported models](https://byloth.github.io/mac-linux/models/)).

## Licence

Each patch is under the licence of the project it modifies.
