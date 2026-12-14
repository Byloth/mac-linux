# Services

Small programs that run in the user's session or as system hooks. Each directory has its own README: what the
service does, what it needs, and how to install and remove it by hand. None of them is installed by another.

| Directory | What it does | Runs as |
| --- | --- | --- |
| [`auto-brightness`](auto-brightness) | Panel brightness follows the ambient light and learns from corrections | user service |
| [`keyboard-backlight`](keyboard-backlight) | Keyboard backlight follows the ambient light and goes out when idle | user service |
| [`standby`](standby) | Suspend turns into hibernation after a while on battery | system (replaces what suspend runs) |

More are being added. Services that are tuned to one model say so, and keep that model's data under
[`models/`](../models).

Settings shared by the services live in one GSettings schema, in [`settings/`](../settings).
