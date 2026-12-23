# Building the GNOME packages and TuneD (Fedora)

Verified with: mutter 51.1, GNOME Shell 51.2, GNOME Settings 51.1, malcontent 0.14.0, TuneD 2.29.0 on Fedora 45.

These are small packages: minutes each, built with Fedora's own compiler and options. The procedure is the same
for all five.

## 1. Make the source package

```sh
cd mac-linux
packaging/fedora/mutter/make-srpm.sh               51.1-1.fc45    mac1
packaging/fedora/gnome-shell/make-srpm.sh          51.2-1.fc45    mac1
packaging/fedora/gnome-control-center/make-srpm.sh 51.1-1.fc45    mac1
packaging/fedora/malcontent/make-srpm.sh           0.14.0-8.fc45  mac1
packaging/fedora/tuned/make-srpm.sh                2.29.0-1.fc45  mac1
```

Each downloads Fedora's source package for that version, test-applies the patches and stops if one does not
apply, and writes `~/mac-linux-build/<package>/rpmbuild/SRPMS/<package>-<version>.mac1.src.rpm`.

Use the versions your Fedora has (`rpm -q mutter gnome-shell gnome-control-center malcontent tuned`). The
patch directories in the repository say which versions they are for. At the time of writing the mutter and Settings
patches are for 51.1 and have not been rebased to 51.2, which is what Fedora 45 ships now: the commands above still
build 51.1, but installing it would replace a newer package with an older one.

## 2. Build

In your own COPR project, as for the kernel:

```sh
copr-cli build my-mac-kernel ~/mac-linux-build/mutter/rpmbuild/SRPMS/mutter-51.1-1.fc45.mac1.src.rpm
```

or locally:

```sh
sudo dnf builddep ~/mac-linux-build/mutter/rpmbuild/SRPMS/mutter-51.1-1.fc45.mac1.src.rpm
rpmbuild --rebuild --define "_topdir $HOME/mac-linux-build/mutter/rpmbuild" \
    ~/mac-linux-build/mutter/rpmbuild/SRPMS/mutter-51.1-1.fc45.mac1.src.rpm
```

The project's packages are built the first way; the local commands are the standard ones and are given for
completeness.

## 3. Install

```sh
cd ~/mac-linux-build/mutter/rpmbuild/RPMS
sudo dnf install x86_64/mutter-5*.rpm noarch/mutter-common-5*.rpm
```

Install every sub-package that you already have installed from the same source package together (mutter and
mutter-common, gnome-shell and gnome-shell-common, and so on): `rpm -qa 'mutter*'` shows which.

mutter and GNOME Shell take effect at the next login, GNOME Settings the next time you open it.

To go back to Fedora's build of a package: `sudo dnf distro-sync <package>` (after removing the exclusion file,
if you installed it, and disabling the COPR repository, if you enabled it: `sudo dnf copr disable byloth/mac-linux`).

## What depends on what

- The **Settings** patches show rows that talk to the services; without the service or its settings schema the
  row stays hidden, so the patched Settings is harmless on its own.
- The **mutter** touchpad patch reads its two speeds from the schema in `settings/`; without it mutter behaves
  as stock.
- **malcontent** is only needed for the screen time per application.
