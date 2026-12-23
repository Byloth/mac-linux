# Bluetooth missing after one boot in five

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8 (December 2026).

**Symptom.** After some boots there is no Bluetooth for the whole session. The kernel log says
`Bluetooth: hci0: command 0x0c03 tx timeout` and `BCM: Reset failed (-110)`. Over 295 archived boots it
happened in 58, about one in five, with no visible pattern. The login screen also stalls for about five
seconds in those boots.

The controller is a Broadcom BCM20703A1 on USB (`05ac:8290`).

**Fix.** Kernel patch `0022`: one standard USB request to the controller before the first Bluetooth command.
With such a request first, eighty reboots out of eighty were good (forty with this code in the driver, forty with a
separate program sending the same request), against five failures in twenty without, on the same kernel. In ordinary
use since: none in the 26 boots logged between 26 November and 23 December.

## What was found

At the USB level a failing boot looks like this: the transfer that carries the very first Bluetooth command
never completes, and from then on the controller answers no control request at all until it is reset. In a
good boot the same transfer completes in a fifth of a millisecond. Everything Linux does before that command
is identical in good and bad boots, across forty captures.

This problem produced more wrong answers than any other in the project. They are listed because each had
evidence behind it, usually a short run of good boots:

- *Resetting the SMC fixes it.* It "fixed" one boot. The failure comes and goes by itself.
- *The camera driver causes it.* Nine failures in thirteen boots with it loaded, none in five without. Then
  failures with it loaded late, and failures before it loaded.
- *USB autosuspend.* Failures with autosuspend off; and a trace showed the controller is never suspended
  before the first command.
- *A command sent too soon after another program touched the controller.* A four-second delay gave five good
  boots out of five. Then a failure with those programs kept away entirely. Five good boots in a row happen by
  chance one time in eight at these odds.
- *Only after a warm reboot.* Six failures in twenty boots after a whole night powered off.
- *The controller is already locked up when Linux first talks to it*, the Mac's firmware having used it at
  power-on. This stood as the conclusion for ten days and is **wrong**: see below.
- *Sending commands the way macOS addresses them.* Accepted by the controller; five failures in twenty.

What settled it was changing one thing at a time over series of twenty reboots on one kernel. A small program
that asked the controller a standard question (`GET_STATUS`) before the Bluetooth driver started always got
an answer, so the controller is alive before the first command. And in every series where a standard request
preceded the first Bluetooth command, the failure did not occur:

| Series of 20 reboots | Failures |
| --- | --- |
| Nothing before the first Bluetooth command | 5 |
| Standard requests from 3 s until the driver starts | 0 |
| Standard requests only in the last fraction of a second | 0 |
| One request sent by the driver itself | 0 |
| The same, repeated | 0 |

**Cause.** The controller locks up when the first control request it receives after start-up is a Bluetooth
(class-specific) one; any standard request first avoids it. That is as far as the evidence goes: why the
controller behaves so is not known.

## The patches

- `0022` (`Bluetooth: btusb: send a standard request to Apple Broadcom controllers before the first HCI
  command`): the fix. It can be turned off with the module parameter `apple_status_first=0`.
- `0008` (`Bluetooth: btusb: reset Apple Broadcom controllers on command timeout`): the safety net, written
  first. If a command does time out, the controller is reset over USB and comes back half a second later, in
  time for the desktop. The mechanism already existed in the driver for other makers' controllers. Its
  description predates the finding above.
- `0011` (`Bluetooth: btusb: hand Apple Broadcom controllers back in HID emulation mode at shutdown`): at
  shutdown macOS puts the controller back into the mode in which it serves Bluetooth keyboards to the Mac's
  firmware, and this patch does the same. It was written when the "already locked up" theory stood. Its own
  effect on the boot failures was tested and is **unproven** (two failures in twenty with it, five without:
  not significant). It is kept because it restores what the firmware expects, and may be dropped.

An udev rule that disabled USB autosuspend for this controller, from the days of the autosuspend theory, was dropped:
btusb turns autosuspend back on when it binds, so the rule never had any effect. The login stall it was meant to cure
was a consequence of the locked-up controller and is gone with the fix.

## Sleep

No Bluetooth failure after a suspend was ever recorded. One thing not to do: unloading the Bluetooth driver
before a suspend makes the machine wake by itself after some twenty seconds.

## Others' reports

The same timeout on the MacBookPro11,4 and 11,5 is reported, unsolved, in the
[Omarchy](https://github.com/omacom/omarchy) project's tracker (issue 12120), with a similar failure rate.

## Check it

```sh
tests/mac-selftest.sh --only bt
journalctl -k -b | grep -c "tx timeout"      # 0
```
