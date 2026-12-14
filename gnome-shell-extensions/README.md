# GNOME Shell extensions

Small extensions that go with the services. Install one by copying its directory to
`~/.local/share/gnome-shell/extensions/` and enabling it; a newly copied extension is seen at the next login.

```sh
cp -r brightness-sync@mac-linux ~/.local/share/gnome-shell/extensions/
# log out and in, then:
gnome-extensions enable brightness-sync@mac-linux
```

| Extension | What it does | Needed by |
| --- | --- | --- |
| [`brightness-sync@mac-linux`](brightness-sync@mac-linux) | The brightness slider and keys follow changes made outside the Shell. Without it, after an automatic change the first key press jumps back to the old value. | [`auto-brightness`](../services/auto-brightness) |
