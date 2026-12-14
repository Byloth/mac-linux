# keyboard-backlight

Verified on: MacBookPro11,5 · GNOME 51. **Work in progress**: the behaviour is in place, the light thresholds
are provisional (see below).

The keyboard backlight behaves as it does under the original system: it follows the ambient light (off when the
room is bright enough to read the keys), goes out after a while without input and comes back at the first key
or touch, and every change is a fade. The level you choose with the brightness keys is remembered, and setting
it to zero keeps the backlight off until you raise it again.

GNOME on its own only offers the keys and a slider.

## How it works

- Backlight through UPower (`org.freedesktop.UPower.KbdBacklight`), which is what GNOME's keys and slider use.
- Ambient light from iio-sensor-proxy.
- Idle and activity from the session's idle monitor (`org.gnome.Mutter.IdleMonitor`).
- A change of the backlight that the service did not make, shortly after user input, is taken as the user's and
  becomes the new level.


**Provisional:** full level up to 40 lux, falling to off at 200 lux, back on below 160 lux; fades of 0.4 s in,
1.5 s out. These are estimates, to be replaced with values measured on the original system.

## Settings

GSettings schema `io.github.byloth.mac-linux.kbd-backlight` (install [`settings/`](../../settings) first):

| Key | Default | Meaning |
| --- | --- | --- |
| `enabled` | `true` | off = the backlight is left alone |
| `idle-timeout` | `30` | seconds without input before it goes out; `0` = never |
| `level` | `0.5` | the level chosen with the keys (0 to 1) |

## Requirements

GNOME (mutter), UPower, iio-sensor-proxy, Python 3 with PyGObject.

## Install (user level, no root)

```sh
install -D -m 0755 mac-kbd-backlight ~/.local/bin/mac-kbd-backlight
install -D -m 0644 mac-kbd-backlight.service ~/.config/systemd/user/mac-kbd-backlight.service
systemctl --user daemon-reload
systemctl --user enable --now mac-kbd-backlight.service
```

Log: `journalctl --user -u mac-kbd-backlight -f`

## Remove

```sh
systemctl --user disable --now mac-kbd-backlight.service
rm ~/.local/bin/mac-kbd-backlight ~/.config/systemd/user/mac-kbd-backlight.service
```
