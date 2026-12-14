# Settings schema

One GSettings schema file, `io.github.byloth.mac-linux.gschema.xml`, holds the settings of the services
(automatic brightness, keyboard backlight, speakers, touchpad speeds, day and night appearance). The services
work without it, with their defaults; our GNOME Settings patches show their rows only when it is installed.

Per user, no root:

```sh
install -D -m 0644 io.github.byloth.mac-linux.gschema.xml ~/.local/share/glib-2.0/schemas/io.github.byloth.mac-linux.gschema.xml
glib-compile-schemas ~/.local/share/glib-2.0/schemas
```

System-wide:

```sh
sudo install -m 0644 io.github.byloth.mac-linux.gschema.xml /usr/share/glib-2.0/schemas/
sudo glib-compile-schemas /usr/share/glib-2.0/schemas
```
