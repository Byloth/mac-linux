# hdmi-audio

Verified on: MacBookPro11,5 (the model with the AMD GPU; external displays are wired to it).

Two things about the sound output of an external display.

**The audio device of the discrete GPU exists only while a display is connected.** Otherwise the sound server
opens it at the start of every session to probe it, which powers the discrete GPU up for about fifteen seconds
each time. A udev rule runs `mac-dgpu-hdmi-audio.sh` on the GPU's display events; the script binds the audio
driver to the device when an external display is connected and unbinds it when there is none. It only looks
while the GPU is already on, so it never wakes it.

**A readable name.** The device is otherwise listed under its PCI database name ("Oland/Hainan/Cape
Verde/Pitcairn HDMI Audio [Radeon HD 7000 Series]"); `52-mac-hdmi-audio.conf` names it "External display".

## Install

```sh
sudo install -D -m 0755 mac-dgpu-hdmi-audio.sh /usr/local/sbin/mac-dgpu-hdmi-audio.sh
sudo install -D -m 0644 91-mac-dgpu-hdmi-audio.rules /etc/udev/rules.d/91-mac-dgpu-hdmi-audio.rules
sudo udevadm control --reload
install -D -m 0644 52-mac-hdmi-audio.conf ~/.config/wireplumber/wireplumber.conf.d/52-mac-hdmi-audio.conf
systemctl --user restart wireplumber
```

## Remove

```sh
sudo rm /usr/local/sbin/mac-dgpu-hdmi-audio.sh /etc/udev/rules.d/91-mac-dgpu-hdmi-audio.rules
sudo udevadm control --reload
rm ~/.config/wireplumber/wireplumber.conf.d/52-mac-hdmi-audio.conf
```
