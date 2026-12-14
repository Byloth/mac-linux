# Wi-Fi

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8 (December 2026).

The Wi-Fi card is a Broadcom BCM43602 driven by the kernel's `brcmfmac`. In ordinary use it works out of the
box. Its problems are all around sleep, and each is described where it belongs:

| Problem | Page | Fix |
| --- | --- | --- |
| Dead after a resume from suspend: every request times out | [Suspend and resume](./suspend-resume#wi-fi-dead-after-resume) | kernel patches `0021`, `0007`, `0020` |
| The machine does not come back from hibernation | [Hibernation](./hibernation-wifi-resume) | kernel patch `0032` |
| A firmware that hangs without reporting a crash (seen once) | [Suspend and resume](./suspend-resume#wi-fi-dead-after-resume) | [`services/wifi-check`](https://github.com/Byloth/mac-linux/tree/main/services/wifi-check) |

The short version: the chip's firmware does not reliably survive being put to sleep and woken. macOS never
asks it to: it has the firmware cut the chip's power for every sleep and loads the chip's firmware afresh at
every wake. The patches make Linux do the same on these machines.

## Things that are not problems

- **The regulatory country changes a few seconds after boot.** The system first sets it from the time zone,
  then the kernel adopts the country that the access point announces. That is standard behaviour and depends
  on the router.
- **`brcmfmac` complains about missing files at boot** (a board-specific configuration file and a regulatory
  blob). The card works without them; whether they would change anything was not investigated.

## Others' reports

The failure after suspend is old and widely reported for this chip, with reloading the driver as the usual
remedy: for example [kernel bug 196019](https://bugzilla.kernel.org/show_bug.cgi?id=196019). On this machine
that remedy turned out to cause the next failure, as the suspend page explains.

Kernel patch `0020` is an upstream change by Sebastian Reichel, already merged for a later kernel and carried
here unchanged.
