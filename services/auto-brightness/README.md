# auto-brightness

Verified on: MacBookPro11,5 · GNOME 51, with kernel patch `0006` (the perceptual backlight scale of the
graphics-switch driver).

Automatic panel brightness that behaves like the original system's: the brightness follows the ambient light
along a line, moves in slow ramps (about 2 s up, 5 s down) only when the light has changed by a fifth or more,
and **learns**: when you correct it with the keys or the slider, the line is rotated so that the same light
gives your brightness the next time.

It replaces GNOME's own automatic brightness, which on this machine has neither the scale nor the learning.

## How it works

- Light from iio-sensor-proxy, about once a second.
- Brightness is read from the kernel's backlight device and written through mutter
  (`org.gnome.Mutter.DisplayConfig.SetBacklight`), so GNOME's slider and keys stay in step; that last part
  needs the [`brightness-sync`](../../gnome-shell-extensions/brightness-sync@mac-linux) Shell extension.
- The line is defined by the level at 0 lux and at 150 lux. It starts from the values the original system
  starts from on this machine, and your corrections move it.
- While GNOME has dimmed the screen for idleness the service stands back.
- Slider at zero means panel off, and the service does not turn it back on.

## Settings

GSettings schema `io.github.byloth.mac-linux.autobrightness` (install [`settings/`](../../settings) first):

| Key | Default | Meaning |
| --- | --- | --- |
| `enabled` | `true` | off = brightness is left alone and nothing is learned |
| `curve` | `(0.1706, 0.5037)` | the learned line; resetting the key restores the defaults |

With our GNOME Settings patches these appear under Displays.

## Model-specific parts

The conversion between GNOME's scale and the panel's light output uses this panel's curve, and the defaults are
this machine's. On another model the service needs that model's curve.

## Requirements

GNOME (mutter), iio-sensor-proxy, Python 3 with PyGObject and GUdev, the `brightness-sync` extension.

## Install (user level, no root)

```sh
install -D -m 0755 mac-autobrightness ~/.local/bin/mac-autobrightness
install -D -m 0644 mac-autobrightness.service ~/.config/systemd/user/mac-autobrightness.service
gsettings set org.gnome.settings-daemon.plugins.power ambient-enabled false   # GNOME's own, replaced by this
systemctl --user daemon-reload
systemctl --user enable --now mac-autobrightness.service
```

Log: `journalctl --user -u mac-autobrightness -f`

## Remove

```sh
systemctl --user disable --now mac-autobrightness.service
rm ~/.local/bin/mac-autobrightness ~/.config/systemd/user/mac-autobrightness.service
gsettings reset org.gnome.settings-daemon.plugins.power ambient-enabled   # GNOME's own automatic brightness again
```
