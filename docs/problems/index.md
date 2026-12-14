# Problems and fixes

One page per problem. They are being written; the list grows as each is finished.

| Area | Problem | Fix lives in |
| --- | --- | --- |
| Sleep | [Suspend and resume](./suspend-resume): black screen, slow resume, waking by itself, Wi-Fi dead after resume | kernel patches, a udev rule |
| Graphics | [The two GPUs](./two-gpus): panel on the wrong GPU, the AMD GPU that cannot be powered back on or off by itself | kernel patches, a service |
| Graphics | [External displays](./external-displays): not noticed, not used by GNOME, last picture kept at logout | kernel patches, udev rules, a service |
| Graphics | [Boot picture and backlight](./boot-picture-backlight): splash in text mode, distorted or tinted logo, brightness scale | kernel patches, initramfs and login screen configuration |
| Sleep | [Hibernation: black screen on resume](./hibernation-wifi-resume) | kernel patch (brcmfmac), initramfs, a sleep hook |

Pages to come cover idle power (framebuffer
compression and the Thunderbolt controller), the speakers, the internal and headset microphones, the camera, and
a number of smaller things. See the [roadmap](/roadmap).
