# energy

Verified on: MacBookPro11,5 · GNOME 51. Not specific to a model.

Battery history and energy use per application, for a "Battery Usage" page like the ones of phones and of the
original system: the charge level over time and, while on battery, how the measured discharge power was shared
among the applications that were running.

It records; the page that shows it is added to GNOME Settings by our patches
([`patches/gnome-control-center`](../../patches/gnome-control-center)), which ask this service over D-Bus
(`io.github.byloth.MacLinux.Energy`). The header of the program describes what is measured and how the energy is
attributed.

Related: the [`app-usage`](../../gnome-shell-extensions/app-usage@mac-linux) extension records which application
is in the foreground, for the screen time per application shown under Wellbeing (that part also needs the
[`malcontent` patch](../../patches/malcontent)).

## Install (user level, no root)

```sh
install -D -m 0755 mac-energy ~/.local/bin/mac-energy
install -D -m 0644 mac-energy.service ~/.config/systemd/user/mac-energy.service
systemctl --user daemon-reload
systemctl --user enable --now mac-energy.service
```

## What is stored

`~/.local/state/mac-energy/energy.db`, readable by the user only, kept 10 days: the battery level once a minute
and, on battery, the energy and CPU time of each application per hour. It never leaves the machine. To clear it:

```sh
systemctl --user stop mac-energy.service
rm -r ~/.local/state/mac-energy
systemctl --user start mac-energy.service
```

## Remove

```sh
systemctl --user disable --now mac-energy.service
rm ~/.local/bin/mac-energy ~/.config/systemd/user/mac-energy.service
rm -r ~/.local/state/mac-energy        # the recorded data
```
