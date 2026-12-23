# Self-test

`mac-selftest.sh` checks, on the running system, that the fixes are in place and working: checks for most kernel
patches, for the patched packages and for the main services. It changes nothing. Kernel patches without a check:
0001, 0002, 0004, 0024, 0025, 0026 (they show on the screen, at boot or with an external display), 0031 (needs a
headset) and 0033 (needs an ear).

Written for the MacBookPro11,5: on another model some checks fail simply because they do not apply.

```sh
sudo ./mac-selftest.sh               # all passive checks, about 40 s
sudo ./mac-selftest.sh --suspend     # plus one suspend and resume cycle (the screen goes off for 25 s)
./mac-selftest.sh --only snd,hib     # only some groups
./mac-selftest.sh --list             # the groups
./mac-selftest.sh                    # without root: the checks that need it are reported as SKIP
```

Each line is `PASS`, `FAIL` or `SKIP`, the check's name, what it verifies (with the kernel patch numbers it
covers) and the value it read. The exit status is 1 if anything failed, 2 if nothing was checked (a skipped check
does not count), and the output is saved under
`~/.local/state/mac-selftest/`.

Run it after booting a new kernel, before making that kernel the default, and after updating a patched package.

| Group | Covers |
| --- | --- |
| `log`, `kernel` | the kernel log is clean; which kernel runs; the SSD is not behind VT-d address translation |
| `gfx` | panel on the Intel GPU, discrete GPU asleep, backlight, panel link, framebuffer compression |
| `tb` | the Thunderbolt controller powers down when idle |
| `smc`, `bat` | SMC wake events, battery charge limit |
| `hib` | hibernation: swap file, the Wi-Fi driver fix, the standby policy, the running kernel's initramfs |
| `wifi`, `bt` | Wi-Fi and Bluetooth up |
| `snd` | codec setup, speaker and microphone chains |
| `cam` | camera driver built for this kernel and loaded |
| `pkg`, `tuned` | patched packages installed, package C-states, power profiles |
| `ext` | our GNOME Shell extensions loaded |
| `efivars`, `ftrace` | the firmware's variables are readable; the function tracer is available |
| `sleep` | with `--suspend`: the cycle, and Wi-Fi, Bluetooth, GPU and log after it |

A check that fails is information, not a verdict: read the value next to it. The documentation page of the
corresponding problem says what the check looks at.
