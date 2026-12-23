# speakers

Verified on: MacBookPro11,5 · PipeWire and WirePlumber on Fedora 45, with kernel patches `0013` and `0014`.
**Tuned to one model**: the equalisation data is that machine's.
The programs were revised on 23 December 2026 (robustness, idle CPU use); that revision was tested
against a private PipeWire without hardware and has not yet been listened to on the machine.

Out of the box the internal speakers sound thin and harsh. The machine has four of them, two tweeters and two
woofers, on two separate outputs of the audio codec; a stock kernel drives them as one stereo pair, and nothing
applies the correction the speakers were designed to be used with.

This service drives the two pairs separately and applies, on PipeWire, the processing the original system
applies on this machine:

- a crossover at about 3 kHz and the equalisation of each pair;
- a loudness compressor, a dynamic high shelf and a soft limiter on each output;
- the two-sample delay of the woofers;
- on top, optionally, the ten-band presets of the Music application ("Small Speakers", "Bass Booster", …).

With headphones plugged in the same output carries the plain signal instead, with its own volume and its own
equaliser setting, and the players are paused when the headphones are pulled out.

The optical digital output, whose transmitter shares the headphone socket, is switched on only while something
plays to it.

The structure of the PipeWire side (one four-channel stream feeding both outputs on one clock) follows
[IgorChicherin/mbp11-3-sound](https://github.com/IgorChicherin/mbp11-3-sound), which does this for the
MacBookPro11,3; the kernel patch that gives the woofers their own PCM device is his too.

## Requirements

- Kernel patches `0013` (the second speaker pair as a separate PCM device) and `0014` (this model uses the
  MacBookPro11 codec setup), and the module option that turns the split on:
  ```sh
  echo "options snd_hda_codec_cs420x split_speakers=1" | sudo tee /etc/modprobe.d/mac-cs4208-split.conf
  ```
  (effective from the next boot). Without it the service still runs, in plain stereo.
- PipeWire with its filter-chain and combine-stream modules, WirePlumber, `alsa-utils`, Python 3 with PyGObject.
- `lsp-plugins-lv2` and `pipewire-module-filter-chain-lv2` for the compressor and the shelf. Without either of them
  the service still runs, with a fixed gain in their place; its log then says `leveller off, dualband off`.
- The model's equalisation data: [`models/macbookpro11-5/speakers-eq.json`](../../models/macbookpro11-5).

## Files

| File | Installed as |
| --- | --- |
| `mac-speakers` | `~/.local/bin/mac-speakers` |
| `mac-speakers.service` | `~/.config/systemd/user/mac-speakers.service` |
| `51-mac-speakers.conf` | `~/.config/wireplumber/wireplumber.conf.d/` (hides the raw outputs, names the microphone) |
| `music-presets.json` | `~/.local/share/mac-speakers/` |
| `speakers-eq.json` (from `models/`) | `~/.local/share/mac-speakers/` |

## Install (user level, no root)

```sh
install -D -m 0755 mac-speakers ~/.local/bin/mac-speakers
install -D -m 0644 mac-speakers.service ~/.config/systemd/user/mac-speakers.service
install -D -m 0644 51-mac-speakers.conf ~/.config/wireplumber/wireplumber.conf.d/51-mac-speakers.conf
install -D -m 0644 music-presets.json ~/.local/share/mac-speakers/music-presets.json
install -D -m 0644 ../../models/macbookpro11-5/speakers-eq.json ~/.local/share/mac-speakers/speakers-eq.json
systemctl --user daemon-reload
systemctl --user restart wireplumber
systemctl --user enable --now mac-speakers.service
sleep 3; pactl set-sink-volume mac_speakers 20%     # a new output starts at 100 %
```

> [!WARNING]
> Pause everything that plays before the first start, and lower the volume before trying any change to the chain. A
> wrong configuration can send full-scale noise to the speakers.

## Use

```sh
mac-speakers list            # the presets
mac-speakers preset "Small Speakers"
mac-speakers preset none     # equaliser off
mac-speakers show            # current settings
```

The preset and the on/off switch are also GSettings keys (`io.github.byloth.mac-linux.speakers`), shown under
Sound in GNOME Settings by our patches. Other settings are in `~/.config/mac-speakers/settings.json`.

The output's label is English or Italian according to the session's language. For the labels in
`51-mac-speakers.conf` see [`translations/`](../translations).

## Remove

```sh
systemctl --user disable --now mac-speakers.service
rm ~/.local/bin/mac-speakers ~/.config/systemd/user/mac-speakers.service \
   ~/.config/wireplumber/wireplumber.conf.d/51-mac-speakers.conf
rm -r ~/.local/share/mac-speakers
systemctl --user restart wireplumber
sudo rm /etc/modprobe.d/mac-cs4208-split.conf     # effective from the next boot
```

Do not leave the module option behind: with it and without the service, only the tweeters play.
