# Boot splash theme

Verified on: MacBookPro11,5 (2880x1800 panel) · Plymouth on Fedora 45.

A Plymouth theme that keeps the firmware's logo where the firmware drew it, puts a spinner below it and the
distribution's logo at the bottom, at boot, shutdown and reboot. It is what Fedora's `bgrt` theme does on PCs;
Macs have no BGRT table for it to read the logo from.

**No image is distributed here.** `build-theme.py` generates the theme on your machine:

- the spinner and its closing animation are drawn by the script;
- the distribution's logo is rendered from the `fedora-logos` package you have installed;
- the remaining small images come from Plymouth's `spinner` theme;
- **the firmware's logo is not included.** Supply your own image of it with `--logo`, or build without it.

## The logo

`--logo` takes a PNG of the logo as your firmware shows it: at its real size in panel pixels, on a black
background, centred in the image. On the MacBookPro11,5 the logo measures 155x189 pixels and sits in the exact
centre of the 2880x1800 panel. The script pads the image so that Plymouth puts it on the same pixels, which is
what makes the hand-over from the firmware invisible.

How you obtain the image is up to you: a capture of your own screen at boot is the exact way. The logo is a
trademark of its owner, and that is why it is not in this repository.

## Build

```sh
sudo dnf install python3-pillow ImageMagick plymouth-theme-spinner fedora-logos
./build-theme.py /tmp/mac-linux --logo ~/my-logo.png      # or without --logo
```

For a panel of another height add `--screen-height N`.

## Install

> [!CAUTION]
> This changes the boot: the theme and its settings are copied into the initramfs. Rebuild the initramfs of
> one kernel only, and keep another boot entry that you know works. A broken splash does not stop the boot,
> but a broken initramfs does.

```sh
sudo rm -rf /usr/share/plymouth/themes/mac-linux
sudo cp -r /tmp/mac-linux /usr/share/plymouth/themes/mac-linux
sudo restorecon -R /usr/share/plymouth/themes/mac-linux
```

In `/etc/plymouth/plymouthd.conf`:

```ini
[Daemon]
Theme=mac-linux
DeviceScale=1
UseSimpledrmNoLuks=0
```

- `DeviceScale=1`: the theme's images are already at the panel's resolution. At scale 2 Plymouth would double
  them and the logo would not line up with the firmware's.
- `UseSimpledrmNoLuks=0`: do not start on the firmware's plain framebuffer, where the splash is drawn striped
  on this panel; wait for the real graphics driver.

Then rebuild the initramfs of the running kernel and check what went in:

```sh
sudo dracut -f /boot/initramfs-$(uname -r).img $(uname -r)
sudo lsinitrd /boot/initramfs-$(uname -r).img | grep -c themes/mac-linux/
```

For the logo to stay intact through the hand-over you also need kernel patch `0002` and the dracut files in
[`config/`](../../config): see
[Boot picture and backlight](https://byloth.github.io/mac-linux/problems/boot-picture-backlight).

## Remove

Set `Theme=bgrt` and `DeviceScale=2` in `/etc/plymouth/plymouthd.conf`, delete
`/usr/share/plymouth/themes/mac-linux`, rebuild the initramfs.

## The firmware's boot picker

Not covered. The picker shown when the machine is started with Option held takes each volume's name and icon
from files on that volume (`.disk_label` and `.VolumeIcon.icns`), which can be written from macOS. Giving the
Linux entry a proper name and icon was prepared here but never installed and verified, so nothing about it is
published.
