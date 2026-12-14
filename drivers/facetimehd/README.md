# facetimehd, mac-linux fork

Driver for the FaceTime HD camera (Broadcom 1570, PCI `14e4:1570`) of Intel Macs.

This is a fork of [patjak/facetimehd](https://github.com/patjak/facetimehd), the reverse-engineered driver by
Patrik Jakobsson and contributors, at its tag **0.7.0.1** (April 2026), with the changes listed below. The
original README is kept as [`README.upstream.md`](README.upstream.md), the licence (GPL-2.0) and the authors'
notices are unchanged, and [`changes-since-0.7.0.1.diff`](changes-since-0.7.0.1.diff) is the complete
difference from that tag.

Version: `0.7.0.1-maclinux.10`. Verified on: MacBookPro11,5.

> [!IMPORTANT]
> **Look at upstream first.** Since 0.7.0.1 the upstream project has gained many changes of its own (it is at
> 0.7.2), including its own versions of some of the fixes below: frame timestamps and sequence numbers, the
> exposure-priority control, frame-rate units. This fork has not been rebased onto it yet, so it is neither a
> superset nor the newest code. It is published because it is what runs on the machine this project was
> developed on, and because its power management is, as far as we know, not upstream. Rebasing onto current
> upstream and offering the remaining changes there is on the [roadmap](https://byloth.github.io/mac-linux/roadmap).

## What this fork changes

**The camera is powered only while something uses it.** Upstream 0.7.0.1 switches the camera on when the driver
loads and never off again: it stays powered at idle, across a warm reboot and through shutdown, and at suspend
the whole video device is destroyed and created again at resume, so applications lose it. Here the firmware's
power switch for the camera (the ACPI method `CMPE`) sits in a PM domain around the PCI bus callbacks, the same
construction the kernel uses for switchable GPUs, and the driver uses ordinary runtime PM: streaming holds a
reference, and the camera is powered down three seconds after the last stream stops (`power/autosuspend_delay_ms`;
the `poweroff_delay_ms` module parameter sets the initial value). The ISP firmware is loaded when a stream
starts. A camera that is off during system suspend is left alone. Controls set while it is off are applied at
the next stream start, and the DMA buffers are bound again at each power-up.

**Frames carry what applications expect.** Timestamp, sequence number and field are set on every buffer (0.7.0.1
left them at zero, and PipeWire-based applications showed the first frame and dropped the rest). A buffer that
failed to be queued is no longer counted as queued.

**Exposure can trade frame rate for light, as the original system does.** The automatic exposure is given a
frame-rate range of 12 to 30 fps instead of a fixed rate, behind the standard control
`V4L2_CID_EXPOSURE_AUTO_PRIORITY` (on by default; off pins the rate). The default frame time is 33 ms.

**Colours are described correctly.** The output is tagged BT.709, limited range, instead of sRGB, which is what
the picture actually is; applications otherwise assume BT.601 and shift the colours.

## What it needs that is not here

The driver uploads Apple's firmware to the camera at every start, and can load a sensor calibration ("set")
file. Neither can be distributed; both come from Apple's own software:

- **`/lib/firmware/facetimehd/firmware.bin`**: required. The upstream project's
  [facetimehd-firmware](https://github.com/patjak/facetimehd-firmware) tool downloads Apple's driver package and
  extracts it.
- **`/lib/firmware/facetimehd/1871_01XX.dat`** (the file this model asks for; others use other numbers):
  optional, but without it the colours are wrong. The upstream wiki explains how to extract the calibration
  files from Apple's Boot Camp driver package.

The documentation site describes, in addition, how to take both from your own macOS installation.

## Building and installing

With DKMS, so that it is rebuilt for every new kernel (you need the kernel's development package):

```sh
sudo mkdir -p /usr/src/facetimehd-0.7.0.1.maclinux.10
sudo cp fthd_*.c fthd_*.h Makefile LICENSE dkms.conf /usr/src/facetimehd-0.7.0.1.maclinux.10/
sudo dkms add facetimehd/0.7.0.1.maclinux.10
sudo dkms install facetimehd/0.7.0.1.maclinux.10
sudo modprobe facetimehd
```

If another facetimehd is installed (a distribution package, or upstream through DKMS), remove it first: two
copies of the same module compete for the device.

By hand, for the running kernel:

```sh
make -C /lib/modules/$(uname -r)/build M=$PWD modules     # add LLVM=1 if the kernel was built with clang
```
