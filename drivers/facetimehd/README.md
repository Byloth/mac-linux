# facetimehd, mac-linux fork

Driver for the FaceTime HD camera (Broadcom 1570, PCI `14e4:1570`) of Intel Macs.

This is a fork of [patjak/facetimehd](https://github.com/patjak/facetimehd), the reverse-engineered driver by
Patrik Jakobsson and contributors, at its tag **0.7.0.1** (April 2026), with the changes listed below. The
original README is kept as [`README.upstream.md`](README.upstream.md), the licence (GPL-2.0) and the authors'
notices are unchanged, and [`changes-since-0.7.0.1.diff`](changes-since-0.7.0.1.diff) is the complete
difference from that tag.

Version: `0.7.0.1-maclinux.11`. Verified on: MacBookPro11,5, except the fixes under "Hardening" below: those were
tested in a virtual machine, with this driver's video and buffer code on top of a simulated camera, and have **not yet
been run on the real one**.

> [!IMPORTANT]
> **Look at upstream first.** Since 0.7.0.1 the upstream project has gained many changes of its own (it is at
> 0.7.2), including its own versions of some of the fixes below: frame timestamps and sequence numbers, the
> exposure-priority control, frame-rate units. This fork has not been rebased onto it yet, so it is neither a
> superset nor the newest code. It is published because it is what runs on the machine this project was
> developed on, and because its power management (cutting the power through the firmware) is not upstream; a different
> runtime power management has been proposed there since
> ([#372](https://github.com/patjak/facetimehd/pull/372)). Rebasing onto current upstream and offering the remaining changes there is on the [roadmap](https://byloth.github.io/mac-linux/roadmap).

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

**Colours are described as macOS describes them.** The output is tagged BT.709, limited range, instead of sRGB;
applications otherwise assume BT.601 and shift the colours. (The samples themselves use the full range, on macOS too:
an application that follows the tag strictly clips the darkest shadows and the brightest highlights.)

**Hardening** (maclinux.11). Any program that can open `/dev/video0` could crash the kernel in two ways (streaming
started before the first buffer was queued, a defect of this fork; a buffer whose preparation failed half-way), and two
more defects let the camera write to memory that was not its own (page lists walked past their end; the format changed
while buffers were allocated). Also fixed: the camera lost until reboot when the firmware does not answer a stop, a
process that could not be killed, data from the firmware used without checks, and the release of the device while it is
open. Several of these were already fixed upstream after 0.7.0.1; the changes follow upstream's where it has them.

## What it needs that is not here

The driver uploads Apple's firmware to the camera at every start, and can load a sensor calibration ("set")
file. Neither can be distributed; both come from Apple's own software:

- **`/lib/firmware/facetimehd/firmware.bin`**: required. The upstream project's
  [facetimehd-firmware](https://github.com/patjak/facetimehd-firmware) tool downloads Apple's update package and
  extracts it, together with the calibration files below.
- **`/lib/firmware/facetimehd/1871_01XX.dat`** (the file this model asks for; others use other numbers):
  optional, but without it the colours are wrong. The
  [upstream wiki](https://github.com/patjak/facetimehd/wiki/Extracting-the-sensor-calibration-files) also explains how
  to extract the calibration files from Apple's Boot Camp driver package.

The files this driver was tested with (`sha256sum`):

| File | Size | SHA-256 |
| --- | --- | --- |
| `firmware.bin`, S2ISP-01.57.00 (macOS 12.7.6) | 1417220 | `240ef2e991f1d089d8228ce11d92b66bfa4b3d7289ec4fee228b64a713024330` |
| `firmware.bin`, S2ISP-01.43.00 (OS X 10.11) | 1425412 | `e3e6034a67dfdaa27672dd547698bbc5b33f47f1fc7f5572a2fb68ea09d32d3d` |
| `1871_01XX.dat` | 19040 | `bf36fbde0668ab7e44368b584f9fa64b5945b01003d04c6e3c6f22c0be0fd5f3` |

## Building and installing

With DKMS, so that it is rebuilt for every new kernel (you need the kernel's development package). If the kernel was
built with Clang, as this project's default and prebuilt kernels are, you also need `sudo dnf install dkms clang lld
llvm`; with a `PLAIN=1` or Fedora kernel, `dkms` is enough:

```sh
sudo mkdir -p /usr/src/facetimehd-0.7.0.1.maclinux.11
sudo cp fthd_*.c fthd_*.h Makefile LICENSE dkms.conf /usr/src/facetimehd-0.7.0.1.maclinux.11/
sudo dkms add facetimehd/0.7.0.1.maclinux.11
sudo dkms install facetimehd/0.7.0.1.maclinux.11
sudo modprobe facetimehd
```

If another facetimehd is installed (a distribution package, or upstream through DKMS), remove it first: two
copies of the same module compete for the device.

By hand, for the running kernel:

```sh
make -C /lib/modules/$(uname -r)/build M=$PWD modules     # add LLVM=1 if the kernel was built with clang
```
