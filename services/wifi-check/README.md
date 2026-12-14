# wifi-check

Verified on: MacBookPro11,5 (BCM43602, `brcmfmac`).

A safety net for one failure that the kernel patches do not catch: after a resume the Wi-Fi chip's firmware
occasionally hangs without setting the flag that kernel patch `0007` looks at. The interface is still there but
every request to it times out.

Eight seconds after each resume `mac-wifi-check` asks the firmware for something trivial; if the request times
out it reloads the driver, and NetworkManager reconnects by itself. When the firmware answers, nothing happens.

## Install

```sh
sudo install -D -m 0755 mac-wifi-check /usr/local/libexec/mac-wifi-check
sudo install -D -m 0755 mac-wifi-check-sleep.sh /usr/lib/systemd/system-sleep/mac-wifi-check-sleep.sh
```

## Remove

```sh
sudo rm /usr/local/libexec/mac-wifi-check /usr/lib/systemd/system-sleep/mac-wifi-check-sleep.sh
```
