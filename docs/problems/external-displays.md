# External displays

<Badge type="tip" text="fixed" /> <Badge type="warning" text="one case open" /> Verified on: MacBookPro11,5 ·
kernel 7.3.8, Fedora 45, GNOME 51 (December 2026).

The HDMI socket and the two Mini DisplayPort sockets are wired to the AMD GPU, which is
[powered off when nothing uses it](./two-gpus#it-never-powers-off-by-itself). An external display therefore has
to wake a GPU that is off, and the desktop has to start using a second GPU in the middle of a session. Each
step failed in its own way.

| Symptom | Cause | Fix |
| --- | --- | --- |
| [A display plugged in is not noticed](#a-display-plugged-in-is-not-noticed) | the GPU that would notice is off | kernel patch `0006` |
| [Noticed, but GNOME does not use it](#noticed-but-gnome-does-not-use-it) | three separate causes | kernel patch `0003`, two udev rules |
| [The GPU wakes at every login](#the-gpu-wakes-at-every-login) | the sound server probes its HDMI audio device | a udev rule and a script |
| [Login screen crashes at boot](#login-screen-crashes-at-boot) | the compositor chose the AMD GPU as its main one | a udev rule |
| [The display keeps the last picture at logout](#the-display-keeps-the-last-picture-at-logout) | nothing clears the AMD GPU's outputs | kernel patch `0025` |
| [Display connected at power-on](#display-connected-at-power-on) | the firmware draws on the AMD GPU | **open** |

Tested with a television on HDMI, a DVI monitor on an HDMI adapter, and a monitor on each Mini DisplayPort
socket through an HDMI adapter. Not tested: a display with a native DisplayPort input, and Thunderbolt
displays.

## A display plugged in is not noticed

**Cause.** Hot-plug detection belongs to the GPU driver, and the GPU is off. The kernel's own documentation of
the gmux says that the switch sees the hot-plug signal of every connector and raises an interrupt for it; the
driver did not use it.

**Fix.** In kernel patch `0006`: on that interrupt the switch driver asks for the AMD GPU to be resumed. Its
driver then finds the display by itself, stays awake while one is connected, and goes back to sleep some ten
seconds after the last one is unplugged.

The Mini DisplayPort sockets pass through the Thunderbolt controller, which this project
[also powers off at idle](https://github.com/Byloth/mac-linux/tree/main/patches/kernel). At first a display
plugged there with the controller off was noticed by nothing. The reason was on the Thunderbolt side (a sleep
bit set on the controller's ports at the wrong moment, kernel patch `0030`); with that corrected the same gmux
interrupt fires and the display lights up while the Thunderbolt controller stays off.

## Noticed, but GNOME does not use it

Three different failures, met in this order, all with the kernel side working: display detected, its modes
read.

**Opening the GPU fails while it wakes.** `Failed to reopen '/dev/dri/card0': … InvalidArgs`. For a GPU under
the kernel's switch, opening it is refused while the switch is "changing state", and the driver held that state
for the second and a half of every wake-up. The compositor, opening it right then, gave up. Fixed in kernel
patch `0003`: no such state during an ordinary wake-up; opening simply waits for it.

**Opening the GPU fails at login.** `Failed to open gpu '/dev/dri/card0': … EBUSY`, and no external display
for the whole session, because the compositor never retries a GPU it could not open. It began without any
update of the desktop's packages. A trace of who opens the device across a login found a third party: the
udev rule of `switcheroo-control` runs a helper on every event of the AMD GPU's device, the helper opens the
device as root, and whoever opens a graphics device first while it has no owner becomes its owner. Session
changes produce such events; the helper and the login manager then wait for the same wake-up and race for the
device. The trace caught the race, though with the login manager winning it: the losing order was never
captured.

Fixed by [`config/udev/30-discrete-gpu.rules`](https://github.com/Byloth/mac-linux/tree/main/config), which
replaces that rule: it marks this GPU as the discrete one without running the helper. No failure in any login
since. This avoids the problem; the helper and the compositor's lack of a retry are unchanged.

**The GPU is added, but no picture.** `Secondary GPU initialization failed (gbm_bo_create failed for secondary
GPU…)`, then every frame refused by the kernel with `Failed to pin framebuffer: -EINVAL`. The compositor
creates its buffers for the second GPU with format modifiers, and that fails with this driver; the same
display had worked with the previous GNOME release. The compositor ships a switch for exactly this, used for
some Intel GPUs: the tag `mutter-device-disable-kms-modifiers`, set for this GPU in
[`config/udev/61-mac-mutter-primary-gpu.rules`](https://github.com/Byloth/mac-linux/tree/main/config). Again
a way around: the failing path itself was not investigated further.

One thing that looks like a fault and is not: after a display is unplugged, its windows return to the panel
about three seconds late. That is the compositor waiting to be sure the display is gone.

## The GPU wakes at every login

**Symptom.** At each login the AMD GPU powered on for some fifteen seconds with no display connected.

**Cause.** The sound server opens every sound device at start-up to see what it offers, including the HDMI
audio device of the AMD GPU; waking that wakes the GPU.

**Fix.** [`services/hdmi-audio`](https://github.com/Byloth/mac-linux/tree/main/services/hdmi-audio): the audio
driver is attached to that device only while an external display is connected.

The GPU still powers on briefly twice at each login, when the session's compositor opens it and when the login
screen's one closes it. That is how the driver's open and close work, and was left alone.

## Login screen crashes at boot

**Symptom.** Console text between the boot splash and the login screen, and the login screen's shell crashing
some 25 seconds into the boot.

**Cause.** The compositor chooses its main GPU by looking for the one with a built-in panel, and here both
have a connector for it. It chose the AMD GPU, which was then powered off under it.

**Fix.** The tag `mutter-device-preferred-primary` on the Intel GPU, in the same udev file as above. Telling
the compositor to ignore the AMD GPU altogether was not an option, since the external sockets are on it.

## The display keeps the last picture at logout

**Symptom.** At logout a television went on showing the session's windows for a second or two, until the
login screen drew its first frame. Unpleasant, and what was on screen stays readable after the session is
closed.

**Cause.** When the last program lets go of a graphics device the kernel restores its console on it, which
clears the screen. The AMD GPU has no console on this machine ([on purpose](./two-gpus#noise-and-a-second-lost-at-every-wake-up)),
so nothing was restored and the outputs kept their last frame.

**Fix.** Kernel patch `0025` (`drm/amdgpu: turn the outputs of an Apple gmux discrete GPU off…`): a minimal
in-kernel client with no picture of its own, whose "restore" switches every output of that GPU off. It does
nothing if the GPU is asleep.

## Display connected at power-on

<Badge type="warning" text="open" />

With an external display connected when the machine is switched on, the firmware puts its picture on the AMD
GPU, and the boot looks wrong: in one boot the splash was drawn on both screens, enlarged on the television
with its elements overlapping; in another the firmware's logo appeared on the television only and the panel
stayed dark until the splash. The shutdown splash is drawn on an external display too, enlarged.

The system works once the desktop is up; this is about the picture during boot and shutdown. The boot splash
program has no option to keep it off one device or output. What is wanted here is the panel as usual and
external displays black, except with the lid closed, where the external display should show everything at the
right scale. Whether this machine boots Linux with the lid closed has not been tried.

## Check it

Plug a display in with the AMD GPU asleep: it should light up within a few seconds, and
`journalctl -b | grep -E "Failed to open gpu|Secondary GPU initialization failed"` should print nothing. Unplug
it: about ten seconds later `/sys/kernel/debug/vgaswitcheroo/switch` shows the AMD GPU `DynOff` again.
