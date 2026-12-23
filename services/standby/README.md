# standby: suspend, then hibernate

Verified on: MacBookPro11,5 · Fedora 45, systemd 262.

Makes every suspend (lid, idle, menu) a "suspend, then hibernate later", so that a machine left asleep does not
empty its battery:

| Battery when going to sleep | What happens |
| --- | --- |
| 50 % or more | hibernates after 24 hours of suspend |
| below 50 % | hibernates after 3 hours |
| on external power | stays suspended |

These are the delays the original system uses on this machine.

**It checks first that hibernation can work.** Before each suspend `mac-sleep` checks that the swap file is on, that
dracut is configured to put resume support in the initramfs (it does not look inside the image: a kernel whose initramfs
was built before that configuration is not recognised), and that the running Wi-Fi driver has the hibernation fix (kernel
patch `0032`, without which this machine hangs with a black screen at power-on). If any of these is missing it
performs a plain suspend and says so in the journal (`journalctl -t mac-sleep`).

On external power the machine still wakes for a moment each time the delay ends, finds the power connected and goes
back to sleep.

> [!WARNING]
> Hibernation writes the content of the memory to the swap file: open documents, passwords and keys that programs
> hold. On a disk that is not encrypted, whoever has the disk can read it, also after the machine has resumed.

## Requirements

Hibernation itself must work first: see
[Hibernation: black screen on resume](https://byloth.github.io/mac-linux/problems/hibernation-wifi-resume) for the
swap file, the initramfs and the kernel patch.

## Files

| File | Installed as | Purpose |
| --- | --- | --- |
| `mac-sleep` | `/usr/local/libexec/mac-sleep` | chooses the delay and runs systemd's sleep program |
| `10-mac-standby.conf` | `/etc/systemd/system/systemd-suspend.service.d/` | makes `systemd-suspend.service` run `mac-sleep` |
| `mac-bootflag-sleep.sh` | `/usr/lib/systemd/system-sleep/` | keeps GRUB's menu hidden at the power-on after a resume |

## Install

```sh
sudo install -D -m 0755 mac-sleep /usr/local/libexec/mac-sleep
sudo install -D -m 0644 10-mac-standby.conf /etc/systemd/system/systemd-suspend.service.d/10-mac-standby.conf
sudo install -D -m 0755 mac-bootflag-sleep.sh /usr/lib/systemd/system-sleep/mac-bootflag-sleep.sh
sudo systemctl daemon-reload
```

Check that what suspend now runs exists, before suspending:

```sh
systemctl cat systemd-suspend.service | grep ^ExecStart
```

## Remove

```sh
sudo rm /etc/systemd/system/systemd-suspend.service.d/10-mac-standby.conf \
        /usr/local/libexec/mac-sleep /usr/lib/systemd/system-sleep/mac-bootflag-sleep.sh
sudo systemctl daemon-reload
```

## Trying it without waiting a day

`/etc/mac-standby-test` holding `2min onac` makes the delay two minutes, also on external power. Delete the file
afterwards.
