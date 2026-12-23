# daylight

Verified on: MacBookPro11,5 · GNOME 51. Not specific to a model.

A day and night wallpaper and the dark style that follow the real sunrise and sunset at your location, instead
of fixed hours: the night image until dawn, a cross-fade to the day image until sunrise, day until sunset, a
cross-fade back until dusk has ended. GNOME's dark style switches with it.

On/off is the GSettings key `enabled` of `io.github.byloth.mac-linux.daylight` (our GNOME Settings patches show it
under Appearance). The two images, the twilight angle and a fixed location are in
`~/.config/mac-daylight/settings.json`; the program's header describes them.

The location is the one GNOME keeps for Night Light, read from its settings: no network, and it is not written to
the journal. Until GNOME has one the service waits for it.

## Install (user level, no root)

```sh
install -D -m 0755 mac-daylight ~/.local/bin/mac-daylight
install -D -m 0644 mac-daylight.service ~/.config/systemd/user/mac-daylight.service
systemctl --user daemon-reload
systemctl --user enable --now mac-daylight.service
```

## Remove

```sh
systemctl --user disable --now mac-daylight.service
rm ~/.local/bin/mac-daylight ~/.config/systemd/user/mac-daylight.service
```
