# Problems and fixes

One page per problem. They are being written; the list grows as each is finished.

| Area | Problem | Fix lives in |
| --- | --- | --- |
| Sleep | [Suspend and resume](./suspend-resume): black screen, slow resume, waking by itself, Wi-Fi dead after resume | kernel patches, a udev rule |
| Sleep | [Hibernation: black screen on resume](./hibernation-wifi-resume) | kernel patch (brcmfmac), initramfs, a sleep hook |

Pages to come cover the discrete GPU and the graphics switch, idle power (framebuffer
compression and the Thunderbolt controller), the speakers, the internal and headset microphones, the camera, and
a number of smaller things. See the [roadmap](/roadmap).
