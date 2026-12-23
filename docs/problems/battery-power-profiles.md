# Battery charge limit and power profiles

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8, Fedora 45, GNOME 51 (December
2026).

Three small things around the battery and GNOME's power settings. The large one, what the machine draws when
idle, is on [its own page](./idle-power).

## No charge limit

**Symptom.** GNOME's "Preserve battery health" switch is missing, and the battery has no
`charge_control_end_threshold` to set by hand.

**Cause.** Two missing pieces. The SMC of these machines has a key for the charge limit, and the kernel's SMC
driver did not expose it. And when it does, nothing happens: a first test with only that change registered
its hook and no attribute appeared. Drivers attach such attributes to batteries through the kernel's "battery
hooks", and those only run for batteries of the ordinary ACPI kind; Apple laptops present theirs through the
Smart Battery System driver, which the hooks never see.

**Fix.** Three kernel patches by **Jordan Brough**, taken from the [Omarchy](https://github.com/omacom/omarchy-pkgs)
kernel and adapted to the version used here. The first two are in mainline Linux since after 7.4
([1](https://git.kernel.org/linus/e8303c339ce44780b6ab40c0cf51836c426a415f),
[2](https://git.kernel.org/linus/da5dd2f71d0a61c007534676bc79e2542831a675)):

- `0017` and `0018` move the battery hooks into a part shared by both kinds of battery;
- `0019` (`hwmon: (applesmc) add charge_control_end_threshold support`) exposes the limit, from 20 to 100 %. It reads the
  value back after writing it, because the SMC silently ignores values it does not accept, and it also moves
  the point at which the charger's light turns green to just below the limit.

With them the switch appears in GNOME Settings and sets the limit to 80 %. Verified: charging stops at 80 %,
and the limit survives an SMC reset because it is applied again at boot.

With a limit set and the charger connected, a battery that is above the limit is not discharged down to it;
it is simply not charged, and drifts down at about one per cent a day.

## "Performance mode temporarily disabled due to high operating temperature"

**Symptom.** In power-saver mode GNOME shows that notice, permanently, on a cool machine.

**Cause.** Not a temperature. TuneD's power-saver profile turns the processor's turbo off, by design. The
part of TuneD that speaks to GNOME (`tuned-ppd`) reports "performance degraded by high temperature" whenever
it finds turbo off, a rule taken over from the daemon it replaces, which never turns turbo off itself and
could therefore take it as a sign of overheating.

**Fix.** TuneD patch `0001` (`ppd: do not report no_turbo as a degradation when the TuneD profile asked for
it`): the report is suppressed when the active profile is itself what turned turbo off. Whether a real thermal
limit is still reported correctly could not be tested. Nothing in this is specific to Macs.

## One power profile for both battery and mains

**Symptom.** The profile chosen in GNOME (power saver, balanced, performance) is a single setting: choose
power saver on battery and the machine stays in it when plugged in, and the other way round.

**Fix.** [`services/power-profile-memory`](https://github.com/Byloth/mac-linux/tree/main/services/power-profile-memory),
a small service in the user's session that remembers the last profile chosen on battery and the last chosen on
mains, and restores each when the power source changes and at login.

## Check it

```sh
cat /sys/class/power_supply/BAT0/charge_control_end_threshold
tests/mac-selftest.sh --only bat,tuned
```
