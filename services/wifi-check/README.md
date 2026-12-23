# wifi-check

Verified on: MacBookPro11,5 (BCM43602, `brcmfmac`).

A safety net for one failure that the kernel patches do not catch: after a resume the Wi-Fi chip's firmware
can hang without setting the flag that kernel patch `0007` looks at. It was seen once, in a deliberately harsh
test; in ordinary use the check has never had to act. The interface is still there but
every request to it times out.

Eight seconds after each resume `mac-wifi-check` asks the firmware for something trivial; if the request times
out it reloads the driver, and NetworkManager reconnects by itself. When the firmware answers, nothing happens.

## Requirements

`iw`, `brcmfmac` as a module, systemd.

## Install

```sh
sudo install -D -m 0755 mac-wifi-check /usr/local/libexec/mac-wifi-check
sudo install -D -m 0755 mac-wifi-check-sleep.sh /usr/lib/systemd/system-sleep/mac-wifi-check-sleep.sh
```

## Remove

```sh
sudo rm /usr/local/libexec/mac-wifi-check /usr/lib/systemd/system-sleep/mac-wifi-check-sleep.sh
```
