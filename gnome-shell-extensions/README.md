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
| [`app-usage@mac-linux`](app-usage@mac-linux) | Records which application is in the foreground while you are active, for the screen time per application under Wellbeing | [`energy`](../services/energy), the `malcontent` patch |
| [`brightness-sync@mac-linux`](brightness-sync@mac-linux) | The brightness slider and keys follow changes made outside the Shell. Without it, after an automatic change the first key press jumps back to the old value. | [`auto-brightness`](../services/auto-brightness) |
| [`dgpu-indicator@mac-linux`](dgpu-indicator@mac-linux) | A top-bar icon while the discrete GPU is powered, and a quick-settings entry listing what uses it, with temperature, clocks and video memory. Read-only: it never wakes or switches the GPU | — (models with two GPUs) |
| [`window-memory@mac-linux`](window-memory@mac-linux) | Remembers where each window was for every arrangement of displays and puts the windows back when that arrangement returns | — |
