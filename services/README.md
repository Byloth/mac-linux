# Services

Small programs that run in the user's session or as system hooks. Each directory has its own README: what the
service does, what it needs, and how to install and remove it by hand. None of them is installed by another.

Each directory also has an `install.sh` that performs the steps its README lists; its first lines say what else it does
(the one for the speakers sets the volume to 20 %, some install the shared settings schema). `--remove` deletes what it
installed; stored settings and the schema stay. The ones for user services run without root and refuse to run with it.

| Directory | What it does | Runs as |
| --- | --- | --- |
| [`auto-brightness`](auto-brightness) | Panel brightness follows the ambient light and learns from corrections | user service |
| [`keyboard-backlight`](keyboard-backlight) | Keyboard backlight follows the ambient light and goes out when idle | user service |
| [`speakers`](speakers) | The four internal speakers as two pairs, with their equalisation and dynamics; headphones on the same output | user service |
| [`microphone`](microphone) | Internal microphone with calibration and noise reduction; follows a headset microphone | user service |
| [`audio-memory`](audio-memory) | Remembers per external display where the sound goes | user service |
| [`hdmi-audio`](hdmi-audio) | The discrete GPU's audio device only while a display is connected | udev rule |
| [`daylight`](daylight) | Wallpaper and dark style follow the real sunrise and sunset | user service |
| [`energy`](energy) | Battery history and energy use per application | user service |
| [`power-profile-memory`](power-profile-memory) | One power profile for battery, one for external power | user service |
| [`gpu-prefs`](gpu-prefs) | Keeps the firmware starting on the integrated GPU | system service |
| [`wifi-check`](wifi-check) | Reloads the Wi-Fi driver if its firmware hung during a resume | sleep hook |
| [`standby`](standby) | Suspend turns into hibernation after a while on battery | system (replaces what suspend runs) |

Static configuration (udev rules, initramfs options) is in [`config/`](../config). Labels in other languages: [`translations/`](translations). Services that are tuned to one model say so, and keep that model's data under
[`models/`](../models).

Settings shared by the services live in one GSettings schema, in [`settings/`](../settings).
