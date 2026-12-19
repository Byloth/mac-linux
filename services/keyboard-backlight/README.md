# keyboard-backlight

Verified on: MacBookPro11,5 · GNOME 51. The key steps, the hardware scale, the fades and the idle time were
measured on macOS on this machine; the light curve and its thresholds are the ones macOS uses there, and could
not be measured (see below).

The keyboard backlight as macOS drives it. GNOME on its own only offers the keys and a slider.

- **It gets brighter as the room gets brighter**, which is the opposite of what one might guess: a dim
  backlight is enough in the dark and is washed out in a lit room.
- **In bright light it goes out**, above about 160 lux, where the keys can be read without it, and comes back
  below about 110 lux. While it is out for that reason the brightness keys do nothing.
- **It goes out together with the screen**: when GNOME dims the screen for inactivity the backlight fades out,
  and it comes back when the screen does. macOS uses a fixed 30 seconds instead; that is available as a setting.
- **What you set with the keys is relative to the light**: the backlight keeps following the room from the
  level you chose. Turned all the way down, it stays off until you raise it.
- Changes are fades. Those you cause (keys, coming back) take 350 ms, going out 500 ms. Those the light causes
  move with the screen's automatic brightness ([`auto-brightness`](../auto-brightness)): 2 s when the room
  gets brighter, 5 s when it gets darker, and only for a change of a fifth or more; macOS uses 350 ms there
  too.

## The model

```
ambient(lux)   0 → 0, 5 → 0.13, 10 → 0.21, 15 → 0.33, 50 → 0.62, 75 → 0.71, 100 → 0.75, 125 → 0.79,
               300 → 1.0, linear in between
P        = clamp(ambient + offset, 0.001, 1)        offset: set by the keys
level    = 200 + 3891 × P    out of 4091            so a lit backlight is never below about 5 %
off        above ambient 0.832, on again below 0.766; when the screen is dimmed or off (or after the idle
           time); when turned all the way down
```

Checked against macOS on this machine: ambient is 0.258 at the 12 lux of the test room, and the levels at
the sixteen key steps are the ones this formula gives (443 at one sixteenth, 2146 at one half, 4091 at full).
The light sensor reports the same lux on both systems. The curve itself and the two thresholds are macOS's
figures and were not measured: on the day of the measurements its light input was stuck at one value.

## How it works

- Backlight through UPower (`org.freedesktop.UPower.KbdBacklight`), which is what GNOME's keys and slider use.
- Ambient light from iio-sensor-proxy.
- "Nobody is there": by default the moment GNOME dims the screen and the moment it restores it. GNOME's power
  daemon asks the Shell for both (`org.gnome.Shell.Brightness.SetDimming`), and the service observes those
  requests on the session bus with `busctl monitor`; it also follows the display's power-save mode. With
  `follow-screen` off, the session's idle monitor (`org.gnome.Mutter.IdleMonitor`) and `idle-timeout`.
- A change of the backlight that the service did not make, shortly after user input, is taken as the user's:
  the offset is set so that the model gives that level in the present light. A change made with nobody at the
  machine is undone; GNOME makes one when it dims the screen, and the backlight used to come back on and stay.

## Settings

GSettings schema `io.github.byloth.mac-linux.kbd-backlight` (install [`settings/`](../../settings) first):

| Key | Default | Meaning |
| --- | --- | --- |
| `enabled` | `true` | off = the backlight is left alone |
| `follow-screen` | `true` | goes out and comes back with the screen's dimming |
| `idle-timeout` | `30` | with `follow-screen` off: seconds without input before it goes out; `0` = never |
| `offset` | `0.4` | what the keys set: the chosen level minus what the light alone would give |
| `muted` | `false` | turned all the way down by the user |

## Requirements

GNOME (mutter, gnome-settings-daemon), UPower, iio-sensor-proxy, systemd's `busctl`, Python 3 with PyGObject.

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
