# Building the packages on Fedora

One script per package. Each takes Fedora's own source package for a version, adds the patches of this
repository, and produces a new **source** package (`.src.rpm`) with a release suffix, ready to be built. Nothing
else: no installation, no root.

```sh
packaging/fedora/kernel/make-srpm.sh 7.3.8-300.fc45 mac1
```

| Script | Fedora package | Patches |
| --- | --- | --- |
| `kernel/make-srpm.sh` | `kernel` | `patches/kernel/<version>` |
| `mutter/make-srpm.sh` | `mutter` | `patches/mutter/<version>` |
| `gnome-shell/make-srpm.sh` | `gnome-shell` | `patches/gnome-shell/<version>` |
| `gnome-control-center/make-srpm.sh` | `gnome-control-center` | `patches/gnome-control-center/<version>` |
| `malcontent/make-srpm.sh` | `malcontent` | `patches/malcontent/<version>` |
| `tuned/make-srpm.sh` | `tuned` | `patches/tuned/<version>` |

What every script does, in order:

1. downloads the source package of the requested version from Fedora (`dnf download --source`, or Koji) and
   checks its signature;
2. unpacks it in a work directory outside the repository (`~/mac-linux-build/<package>`, or
   `$MAC_LINUX_BUILD/<package>`);
3. **test-applies the patches** on the unpacked sources and stops if one does not apply cleanly, so a source
   package is never produced from a patch that needs attention;
4. adds the patches and the release suffix to the spec file;
5. writes the source package to `rpmbuild/SRPMS/` in the work directory.

The full procedure, including how to build and install the result, is in the documentation:
[Building it yourself](https://byloth.github.io/mac-linux/guide/build/).

The kernel script has two forms; see its first lines and
[Building the kernel](https://byloth.github.io/mac-linux/guide/build/kernel).
