# audio-memory

Verified on: MacBookPro11,5 · PipeWire (through `pactl`) on Fedora 45. Not specific to a model.

Remembers, for each external display (recognised by its EDID), whether you sent the sound to the display or kept
it on the computer, and brings that choice back when the display is connected again. When the display goes away
the sound returns to the output that was in use on the computer, not to whatever the session falls back to. A
display never seen before changes nothing.

## Install (user level, no root)

```sh
install -D -m 0755 mac-audio-memory ~/.local/bin/mac-audio-memory
install -D -m 0644 mac-audio-memory.service ~/.config/systemd/user/mac-audio-memory.service
systemctl --user daemon-reload
systemctl --user enable --now mac-audio-memory.service
```

The choices are kept in `~/.local/state/mac-audio-memory.json`.

## Remove

```sh
systemctl --user disable --now mac-audio-memory.service
rm ~/.local/bin/mac-audio-memory ~/.config/systemd/user/mac-audio-memory.service
```
