# Camera

<Badge type="tip" text="fixed" /> <Badge type="warning" text="one problem open" /> Verified on: MacBookPro11,5
· kernel 7.3.3, Fedora 45 (November 2026). The driver has been changed since (robustness fixes, see
[below](#hardening)): those changes were tested in a virtual machine and have not yet been run on the camera.

The FaceTime HD camera of these machines is a PCI device with its own image processor, and has no driver in
the Linux kernel. The out-of-tree driver [`facetimehd`](https://github.com/patjak/facetimehd), by Patrik
Jakobsson and contributors, is the result of reverse engineering that processor's protocol and is what makes
the camera work at all. This project carries a fork of its version 0.7.0.1, in
[`drivers/facetimehd`](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd), with the changes
described here.

| Problem | Cause | Fix |
| --- | --- | --- |
| [Does not build on current kernels](#smaller-fixes) | a removed kernel function | in the fork |
| [GNOME's Camera shows one frame, then freezes](#only-the-first-frame) | frames without timestamps | in the fork |
| [Always powered; lost at every suspend](#power) | the driver never switched it off | runtime power management, in the fork |
| [Orange picture](#orange-picture) | the sensor's calibration file is missing | extract it from Apple's software |
| [Dark and noisy in room light](#dark-and-noisy-in-room-light) | a unit error fixed the frame rate at 30 | in the fork |
| [Darker than macOS in ordinary indoor light](#still-darker-in-ordinary-indoor-light) | not established | **open** |

::: info Upstream has moved
Since the fork was made, upstream has released 0.7.2 with its own fixes for several of the same problems
(timestamps, the frame-rate units, automatic exposure lowering the frame rate). They were written
independently; the two have not been compared in detail. If you do not need the power management below, try
upstream first. Rebasing what remains onto upstream and offering it there is on the [roadmap](/roadmap).
:::

The camera's firmware and its calibration files are Apple's and are not distributed here or by upstream; the
[driver's README](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd) says how to obtain them.

## Only the first frame

**Symptom.** The camera works in a browser's video call, but GNOME's Camera application shows the first frame
and never updates.

**Cause.** The driver declared that its frames carry timestamps and never set them, nor the frame counter:
every frame was stamped zero. Browsers ignore that; GStreamer and PipeWire show the first frame and discard
the rest as late.

**Fix.** Timestamp, sequence number and field are set on every frame.

## Power

**Symptom.** The camera was switched on when the driver loaded and never switched off, at idle, across a
warm reboot, in sleep. And at every suspend the driver tore the video device down and created it again on
resume: applications lost the camera, and the resume took five seconds longer for the firmware reload.

macOS powers the camera only while it is streaming.

**Fix.** Standard runtime power management. A stream holds the camera on; three seconds after the last one
stops it is powered off, through the firmware's power switch for it, which is wrapped in a power domain the
same way the kernel does for switchable GPUs. Its firmware is loaded when a stream starts. At system suspend a
camera that is off needs nothing at all; one in use is stopped (the application gets an error) and comes back
powered.

Measured: captures work first time, also after suspends; the camera's part of a suspend is under 0.2 s and of
a resume 0.1 s.

This took six versions, each wrong in a different way about the order of "restore power", "restore the PCI
configuration" and "talk to the device". One is worth mentioning: a version that powered the camera on for the
duration of every sleep, only to avoid a harmless log message, was slower and drained the battery in sleep,
and was thrown away the next day.

As for any device that is fully powered off, reading its PCI configuration (`lspci -vv`) powers it on for a
few seconds.

## Orange picture

**Symptom.** A strong orange tint, with `Direct firmware load for facetimehd/1871_01XX.dat failed` in the
kernel log.

**Cause.** That file is the sensor's calibration data, and without it the processor has no colour
calibration. It is not part of the firmware file. Upstream
[documents how to extract it](https://github.com/patjak/facetimehd/wiki/Extracting-the-sensor-calibration-files) from
Apple's camera driver for Windows. The same data is in macOS's own camera driver, which is where the author took it
from; that procedure is not written up yet. With the file in
`/lib/firmware/facetimehd/` the colours are neutral.

A newer camera firmware than the one upstream's tool extracts exists in later macOS versions. It was tried,
on the theory that it filters noise better: it works, and the noise is the same.

## Hardening {#hardening}

A review of the driver in December 2026 found that any program able to open the camera's device could crash the kernel,
and that in two cases the camera could be made to write to memory that was not its own. One of the defects came from
this fork's power management, the others from upstream, which has fixed some of them since. They are corrected in version
`0.7.0.1-maclinux.11`; the driver's README lists them. They were reproduced, and the corrections verified, in a virtual
machine with a simulated camera; the corrected version has not been run on the real one yet.

## Dark and noisy in room light

**Symptom.** Indoors the picture was darker and grainier than on macOS.

**Cause.** In low light a camera should lengthen the exposure, lowering the frame rate, before it raises the
gain. macOS lets this camera go down to 12 frames a second. The driver sent the camera its frame-rate limits
in the wrong unit: a frame *time* where a frame *rate* was expected. The camera understood "40 frames a
second" for both limits and ran at a fixed 30 whatever the light. Measured: 33 ms between frames while the
driver reported 25 fps.

**Fix.** The limits are sent as rates: 30 at most, 12 at least. The lower limit follows the standard control
"exposure, auto priority" (on by default); with it off the camera holds 30 fps. In dim light the picture now
arrives at 12 fps, and the noise between frames is 28 % lower.

The driver also tags its frames as BT.709, as macOS does; it declared nothing specific before.

::: details A wrong turn: tuning the picture by hand
Before the cause was found, contrast and brightness were raised by hand to approach a reference photograph and
made permanent. It later turned out to amplify the grain and crush the shadows to black, and was removed.
Whole-frame statistics had misled the comparison: they depend on what is in the frame.
:::

## Still darker in ordinary indoor light

<Badge type="warning" text="open" />

Compared with macOS in four scenes, with the same statistics computed on both:

| Scene | Linux | macOS | |
| --- | --- | --- | --- |
| In front of a strong lamp | mean luma 86 | 85 | equal |
| Evening room light, face in shade | 87 | 118 | **Linux darker** |
| One LED strip | 26 | 22 | equal |
| Dark | 2 | 3 | equal |

In the second scene, the ordinary one, macOS exposes more: the face is lit and the wall behind clips, where
Linux keeps a middle value and leaves the face in shadow. Refuted: a different gain limit (the third scene
reaches the same limit), a different output range, a different sensor mode.

The cause has since been measured on macOS, in the same scene with and without a person in the frame: **macOS
exposes for the face.** With the chair empty its picture has the same brightness as Linux's (mean 88 to 90);
with a person it raises the gain until the face is properly exposed (mean 120), within one to three frames of
detecting it. In front of a strong lamp the same mechanism lowers the exposure. On Linux the picture is the
same with or without a face, so the camera's processor is either not detecting faces or not using them for the
exposure. What the driver has to give it for that is the open part.

Two smaller differences: the camera's temporal noise filter appears somewhat weaker than on macOS, and
shadows carry a little less colour.

## Smaller fixes

The fork also builds on current kernels (a string function the kernel removed), frees the camera's memory,
and fixes a crash at the second power-up and two error paths. The full list is in the
[driver's README](https://github.com/Byloth/mac-linux/tree/main/drivers/facetimehd).

## Check it

```sh
tests/mac-selftest.sh --only cam
cat /sys/bus/pci/devices/0000:05:00.0/power/runtime_status     # suspended when no application uses it
```
