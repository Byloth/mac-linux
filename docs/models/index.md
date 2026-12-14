# Supported models

What "supported" means here: the fixes were developed or verified on that exact model by someone who had it on
the desk. Hardware that is merely similar is listed as untested.

| Model | Identifier | Status |
| --- | --- | --- |
| MacBook Pro 15" Retina, Mid 2015, with Radeon R9 M370X | `MacBookPro11,5` | **Supported.** Everything on this site was developed on it. |
| MacBook Pro 15" Retina, Mid 2015, Intel graphics only | `MacBookPro11,4` | Untested. Same generation and most of the same parts; the kernel patches that match on it are written to cover it. |
| MacBook Air of the same period | | Planned. |
| iMac of the same period | | Planned. |

Find your model identifier with:

```sh
cat /sys/class/dmi/id/product_name
```

## How models are handled

- **Kernel patches** form one series. Each patch that depends on the machine checks for it (by DMI name, by a
  device's subsystem ID or by an ACPI method being present), so they can all be applied together.
- **Services** are either generic or tuned to one model. The speaker equalisation and the microphone
  calibration, for instance, are measurements of one machine's transducers and are wrong for any other.
  Model-specific data lives under `models/<identifier>/` in the repository.
- **Problem pages** state the models each fix was verified on.
- **The self-test** recognises the model and skips the checks that do not apply.

## Other Macs

Macs with a T2 chip (2018–2020) and Apple Silicon Macs are different platforms with their own projects:
[t2linux](https://t2linux.org/) and [Asahi Linux](https://asahilinux.org/).
