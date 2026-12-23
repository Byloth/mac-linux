# microphone

Verified on: MacBookPro11,5 · PipeWire and WirePlumber on Fedora 45. **Partly tuned to one model**: the
calibration equaliser in `mac-mic.conf` is that machine's (the block is marked `MODEL-SPECIFIC`).

The internal microphone as the original system delivers it to applications: the calibration equaliser of the
two capsules, stationary noise reduction (the fans, the room) and a high-pass filter. On Linux the raw signal
reaches applications as it comes out of the codec.

The processed input appears as a separate device, "Internal microphone (noise reduction)", and becomes the
default; the raw microphone stays available next to it. Nothing is opened until an application records.

With a headset plugged in (kernel patch `0031` switches the capture to its microphone), `mac-mic-jack` sets the
calibration cuts to zero, since they belong to the internal capsules, and restores them when it is unplugged.

## Files

| File | Installed as | Purpose |
| --- | --- | --- |
| `mac-mic.conf` | `~/.config/pipewire/mac-mic.conf` | the chain: equaliser, then noise reduction (PipeWire's echo-cancel module with WebRTC) |
| `mac-mic.service` | `~/.config/systemd/user/` | runs the chain as its own PipeWire client; sets the codec's capture gain |
| `mac-mic-jack`, `mac-mic-jack.service` | `~/.local/bin/`, `~/.config/systemd/user/` | follows the headset microphone |
| `52-mac-mic.conf` | `~/.config/wireplumber/wireplumber.conf.d/` | keeps the playback device as the clock master, so that opening the microphone does not click in what is playing |
| `10-mac-quantum.conf` | `~/.config/pipewire/pipewire.conf.d/` | caps the quantum at 1024, for the same reason |

## Requirements

PipeWire with the filter-chain and echo-cancel modules (WebRTC), WirePlumber, `alsa-utils`, Python 3.

## Install (user level, no root)

```sh
install -D -m 0644 mac-mic.conf ~/.config/pipewire/mac-mic.conf
install -D -m 0644 10-mac-quantum.conf ~/.config/pipewire/pipewire.conf.d/10-mac-quantum.conf
install -D -m 0644 52-mac-mic.conf ~/.config/wireplumber/wireplumber.conf.d/52-mac-mic.conf
install -D -m 0755 mac-mic-jack ~/.local/bin/mac-mic-jack
install -D -m 0644 mac-mic.service mac-mic-jack.service -t ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable mac-mic.service mac-mic-jack.service
systemctl --user restart pipewire wireplumber     # sound stops for a moment
systemctl --user start mac-mic.service
pactl set-default-source mac_mic
```

For the device label in another language see [`translations/`](../translations).

## Remove

```sh
pactl set-default-source alsa_input.pci-0000_00_1b.0.capture.0.0      # the plain input again
systemctl --user disable --now mac-mic.service mac-mic-jack.service
rm ~/.config/pipewire/mac-mic.conf ~/.config/pipewire/pipewire.conf.d/10-mac-quantum.conf \
   ~/.config/wireplumber/wireplumber.conf.d/52-mac-mic.conf ~/.local/bin/mac-mic-jack \
   ~/.config/systemd/user/mac-mic.service ~/.config/systemd/user/mac-mic-jack.service
systemctl --user daemon-reload
```
