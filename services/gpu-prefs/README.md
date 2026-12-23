# gpu-prefs

Verified on: MacBookPro11,5 (the model with two GPUs).

Keeps the firmware starting with the panel on the integrated GPU.

The firmware decides which GPU drives the panel at power-on from an EFI variable, `gpu-power-prefs`. With it set
to "integrated", Linux starts on the Intel GPU from the first frame. The variable does not last: the original system
clears it whenever it runs, and on this machine it was also missing at 26 Linux boots out of 26, most of them after
another Linux boot (what removes it is not known). Without it the next boot would start on the discrete GPU (the
kernel then moves the panel by itself, kernel patch `0012`, but later and less cleanly).

`mac-gpu-prefs.service` runs at boot when the variable is missing, in practice always, and writes it back; it takes
effect from the following boot.

> [!WARNING]
> This writes a firmware (NVRAM) variable. It is a single, well-known one, and the value is the one the
> firmware itself understands as "integrated GPU", but treat anything that writes firmware variables with care,
> and do not install it on a model with a single GPU.

## Install

```sh
sudo install -D -m 0755 mac-gpu-prefs /usr/local/libexec/mac-gpu-prefs
sudo install -D -m 0644 mac-gpu-prefs.service /etc/systemd/system/mac-gpu-prefs.service
sudo systemctl daemon-reload
sudo systemctl enable mac-gpu-prefs.service
```

## Remove

```sh
sudo systemctl disable mac-gpu-prefs.service
sudo rm /etc/systemd/system/mac-gpu-prefs.service /usr/local/libexec/mac-gpu-prefs
```
