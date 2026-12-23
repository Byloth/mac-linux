# Building the kernel (Fedora)

Verified with: `kernel-7.3.8-300.fc45`, Fedora 45. The source package step is run for every build of the
project; see the notes on each build route below for what has and has not been tried.

::: warning Which Fedora kernel (December 2026)
The series applies to 7.3.8 and 7.3.9; the author runs 7.3.9. It does **not** apply yet to 7.3.10, which Fedora has
released with security fixes: patch `0003` and the BORE scheduler of the default form need work first. Until then you
choose between Fedora's 7.3.10 without the fixes of this site and 7.3.9 with them.
:::

## 1. Make the source package

```sh
cd mac-linux
packaging/fedora/kernel/make-srpm.sh 7.3.8-300.fc45 mac1
```

The first argument is the Fedora kernel version to start from (`dnf list --showduplicates kernel` shows what
exists; the repository has patches for the versions listed under `patches/kernel`). The second is a suffix for
the package release, so that your build is distinguishable from Fedora's: the kernel will call itself
`7.3.8-300.mac1.fc45.x86_64`.

The script downloads Fedora's source package and checks its signature, test-applies every patch on Fedora's
tree, lists those that do not apply cleanly and stops if there are any, and writes
`~/mac-linux-build/kernel/rpmbuild/SRPMS/kernel-7.3.8-300.mac1.fc45.src.rpm`. It needs no root and takes a
minute or two. Fedora removes a kernel from its repositories when the next one arrives; the script then takes the
source package and Fedora's signature for it from Koji, Fedora's build system, and checks them in the same way.

It ends with a line such as `== all 34 patches apply cleanly on kernel-7.3.8-300.fc45` (33 with
`PLAIN=1`).

### Two forms {#two-forms}

| | Default | `PLAIN=1` |
| --- | --- | --- |
| Patches | the 33 of the series, plus [`extras/`](https://github.com/Byloth/mac-linux/tree/main/patches/kernel/7.3.8/extras) (the BORE scheduler) | the 33 of the series |
| Configuration | Fedora's, plus full preemption and BORE; minus what Clang and LTO exclude (see below) | Fedora's |
| Compiler | Clang with ThinLTO, `-march=haswell` | Fedora's default |
| Status | what the author builds and runs, and what the prebuilt packages are | source package produced and patches verified; not built and run since the project's first kernels |

```sh
PLAIN=1 packaging/fedora/kernel/make-srpm.sh 7.3.8-300.fc45 mac1
```

If all you want is the fixes, `PLAIN=1` is the conservative choice; it is also the one you would be the first
to run for a while, so keep your fallback kernel.

`-march=haswell` means the default form runs on Haswell and later processors only. That covers the Macs this
project is about; it would not boot on an older machine.

Building with Clang and LTO leaves out the parts of the kernel written in Rust, because `CONFIG_RUST` cannot be combined
with LTO and BTF: no Binder, so no Waydroid, and the kernel's panic screen shows text instead of a QR code. `PLAIN=1`
keeps them.

In both forms the spec is told to build only the base kernel and its development package: no debug variant,
tools, self-tests or documentation.

## 2. Build it

### In your own COPR project

This is how the project's kernels are built.

```sh
sudo dnf install copr-cli            # and an API token from https://copr.fedorainfracloud.org/api/
copr-cli create my-mac-kernel --chroot fedora-45-x86_64
copr-cli build my-mac-kernel ~/mac-linux-build/kernel/rpmbuild/SRPMS/kernel-7.3.8-300.mac1.fc45.src.rpm
```

A kernel takes between half an hour and three quarters of an hour there, plus the time in the queue. Enable the project on the Mac with
`sudo dnf copr enable <you>/my-mac-kernel`.

### Locally

```sh
sudo dnf builddep ~/mac-linux-build/kernel/rpmbuild/SRPMS/kernel-7.3.8-300.mac1.fc45.src.rpm
rpmbuild --rebuild --define "_topdir $HOME/mac-linux-build/kernel/rpmbuild" \
    ~/mac-linux-build/kernel/rpmbuild/SRPMS/kernel-7.3.8-300.mac1.fc45.src.rpm
```

The packages end up in `~/mac-linux-build/kernel/rpmbuild/RPMS/x86_64/`. On the machine this project was
developed on (a four-core i7 of 2014) a kernel build took a few hours with Fedora's compiler; the project's
kernels have been built on the build service since, so there is no local timing for the Clang form.

## 3. Install it, keeping a way back

Install the new kernel **next to** the ones you have. Fedora keeps several kernels installed and adds a boot
entry for each.

```sh
cd ~/mac-linux-build/kernel/rpmbuild/RPMS/x86_64     # or from your COPR project, by name
sudo dnf install ./kernel-7.3.8-300.mac1*.rpm ./kernel-core-*.rpm ./kernel-modules-*.rpm ./kernel-devel-*.rpm
```

`kernel-devel` is needed if you use the camera driver: DKMS builds it against it, and for the default form it also needs
`clang`, `lld` and `llvm`.

Then reboot. If the new kernel does not start, pick the previous one in the GRUB menu; nothing of the old kernel has been touched.
Fedora hides the menu after a boot that went well and shows it by itself after one that did not; to get it in
any case, press `Esc` while the machine starts.

## 4. Check it

```sh
cd ~/mac-linux                        # wherever you cloned the repository
uname -r                              # …mac1…
sudo tests/mac-selftest.sh --suspend
```

The self-test covers most of the patches; what it leaves out is listed in
[`tests/`](https://github.com/Byloth/mac-linux/tree/main/tests).

## When Fedora releases a new kernel

Run the script again with the new version. Within a stable series the patches often apply unchanged (7.3.8 to
7.3.9), but not always (7.3.10), and the script uses the patch directory of the nearest version. When some do not, the
script names them and stops. Fixing that is real work on the patch, not a matter of forcing it: the pages under
[Problems and fixes](/problems/) explain what each patch is for, which is what you need to carry it forward.
