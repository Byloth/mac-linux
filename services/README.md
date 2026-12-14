# Services

Small programs that run in the user's session or as system hooks. Each directory has its own README: what the
service does, what it needs, and how to install and remove it by hand. None of them is installed by another.

| Directory | What it does | Runs as |
| --- | --- | --- |
| [`auto-brightness`](auto-brightness) | Panel brightness follows the ambient light and learns from corrections | user service |
| [`keyboard-backlight`](keyboard-backlight) | Keyboard backlight follows the ambient light and goes out when idle | user service |
| [`speakers`](speakers) | The four internal speakers as two pairs, with their equalisation and dynamics; headphones on the same output | user service |
| [`microphone`](microphone) | Internal microphone with calibration and noise reduction; follows a headset microphone | user service |
| [`audio-memory`](audio-memory) | Remembers per external display where the sound goes | user service |
| [`hdmi-audio`](hdmi-audio) | The discrete GPU's audio device only while a display is connected | udev rule |
| [`standby`](standby) | Suspend turns into hibernation after a while on battery | system (replaces what suspend runs) |

More are being added. Labels in other languages: [`translations/`](translations). Services that are tuned to one model say so, and keep that model's data under
[`models/`](../models).

Settings shared by the services live in one GSettings schema, in [`settings/`](../settings).
