# power-profile-memory

Verified on: MacBookPro11,5 · Fedora 45 with tuned-ppd. Not specific to a model.

Remembers the power profile last chosen on battery and the one last chosen on external power, and brings each
back when the power source changes and at login. The power profiles daemon alone keeps a single profile for
both.

## Install (user level, no root)

```sh
install -D -m 0755 mac-power-profile-memory ~/.local/bin/mac-power-profile-memory
install -D -m 0644 mac-power-profile-memory.service ~/.config/systemd/user/mac-power-profile-memory.service
systemctl --user daemon-reload
systemctl --user enable --now mac-power-profile-memory.service
```

## Remove

```sh
systemctl --user disable --now mac-power-profile-memory.service
rm ~/.local/bin/mac-power-profile-memory ~/.config/systemd/user/mac-power-profile-memory.service
```
