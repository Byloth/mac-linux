# Supported models

What "supported" means here: the fixes were developed or verified on that exact model by someone who had it on
the desk. Hardware that is merely similar is listed as untested.

| Model | Identifier | Status |
| --- | --- | --- |
| MacBook Pro 15" Retina, Mid 2015, with Radeon R9 M370X | `MacBookPro11,5` | **Supported.** Everything on this site was developed on it. |
| MacBook Pro 15" Retina, Mid 2015, Intel graphics only | `MacBookPro11,4` | Untested. Same generation and most of the same parts. Patches `0014`, `0027`, `0028`, `0031` and `0033` name it as well; `0009` (slow resume) and the backlight curve of `0006` are limited to the 11,5. |
| MacBook Air of the same period | | Planned. |
| iMac of the same period | | Planned. |

Find your model identifier with:

```sh
cat /sys/class/dmi/id/product_name
```

## How models are handled

- **Kernel patches** form one series, meant to be applied together. Most patches that depend on the machine check for it
  (by DMI name, by a device's subsystem ID or by an ACPI method being present). Some only check for the graphics
  switch: `0003`, `0005`, `0006` (except the backlight curve), `0012` and `0015` act on **any** Mac that has one, and
  `0016` on any Haswell or Broadwell laptop without a VGA port.
- **Do not run this kernel on a Mac with a T2 chip and an AMD GPU.** Those have a graphics switch too, and
  [cutting the GPU's power this way is reported to hang them](https://lkml.iu.edu/2611.1/22156.html).
- **Services** are either generic or tuned to one model. The speaker equalisation and the microphone
  calibration, for instance, are measurements of one machine's transducers and are wrong for any other.
  Model-specific data is being collected under `models/<identifier>/`; the microphone's and the panel's are still inside
  their services.
- **Problem pages** state the models each fix was verified on.
- **The self-test** is written for the MacBookPro11,5 and does not look at the model: elsewhere, a failure may only mean
  that the check does not apply.

## Other Macs

Macs with a T2 chip (2018–2020) and Apple Silicon Macs are different platforms with their own projects:
[t2linux](https://t2linux.org/) and [Asahi Linux](https://asahilinux.org/).
