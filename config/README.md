# Configuration files

Static configuration that goes with the fixes: no programs, only rules and options. Each file explains itself in
its first lines; the table says where it goes and when it takes effect.

Verified on: MacBookPro11,5 · Fedora 45.

| File | Install as | Why | Effective |
| --- | --- | --- | --- |
| `udev/61-mac-mutter-primary-gpu.rules` | `/etc/udev/rules.d/` | The panel is wired to the Intel GPU; without the tag mutter can pick the AMD GPU as primary and break when that one is powered down. It also turns KMS modifiers off on the AMD GPU: with them mutter 51 shows no picture on an external display | next login |
| `udev/30-discrete-gpu.rules` | `/etc/udev/rules.d/` | Replaces switcheroo-control's rule of the same name, whose helper wakes the sleeping discrete GPU on every event and can make a login fail | at once (`udevadm control --reload`) |
| `udev/99-zz-mac-gmux-backlight.rules` | `/etc/udev/rules.d/` | Stops a journal message at every brightness change when the backlight's save/restore service is masked (see the [boot picture page](https://byloth.github.io/mac-linux/problems/boot-picture-backlight#brightness)) | at once |
| `udev/90-mac-ssd-no-d3cold.rules` | `/etc/udev/rules.d/` | Keeps the internal SSD's port out of D3cold: about two seconds less per suspend and resume cycle. Matches Apple's original Samsung SSD (`144d:a801`) only | next boot |
| `dracut/90-mac-no-dgpu.conf` | `/etc/dracut.conf.d/` | No discrete GPU driver in the initramfs: it kept the initramfs busy for seconds and the boot splash fell back to text | next initramfs build |
| `dracut/91-mac-early-i915.conf` | `/etc/dracut.conf.d/` | Loads the graphics-switch driver early so that the Intel driver starts without delay | next initramfs build |
| `dracut/92-mac-no-hda-initramfs.conf` | `/etc/dracut.conf.d/` | Keeps the audio controller driver out of the initramfs, where it probed too early and found no codec | next initramfs build |
| `gdm/96-mac-no-ambient` | `/etc/dconf/db/gdm.d/` (then `dconf update`) | No automatic brightness on the login screen, where our service does not run | next boot |
| `dnf/90-mac-no-fedora-kernel.repo` | `/etc/dnf/repos.override.d/` | Stops Fedora's updates from replacing the patched kernel and GNOME packages | next `dnf` run |

> [!CAUTION]
> The `dracut` files change what goes into the initramfs, that is, the boot. They do nothing until an initramfs
> is built (a kernel installation, or `dracut --force`); before you build one, make sure another kernel entry
> that you know works is installed. `90` and `91` belong together with kernel patch `0012` (the panel moved to the Intel
> GPU at boot): it only works if the graphics-switch driver loads before the AMD one. The `dnf` file only makes sense while you install the patched packages:
> with it in place and no patched build available, those packages stop updating, **security fixes included**:
> `dnf advisory list --security` shows what is being held back.
