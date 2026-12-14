# Self-test

`mac-selftest.sh` checks, on the running system, that the fixes are in place and working: one or more checks for
every kernel patch and for the patched packages and the services. It changes nothing.

Written for the MacBookPro11,5: on another model some checks fail simply because they do not apply.

```sh
sudo ./mac-selftest.sh               # all passive checks, about 40 s
sudo ./mac-selftest.sh --suspend     # plus one suspend and resume cycle (the screen goes off for 25 s)
./mac-selftest.sh --only snd,hib     # only some groups
./mac-selftest.sh --list             # the groups
./mac-selftest.sh                    # without root: the checks that need it are reported as SKIP
```

Each line is `PASS`, `FAIL` or `SKIP`, the check's name, what it verifies (with the kernel patch numbers it
covers) and the value it read. The exit status is 1 if anything failed, and the output is saved under
`~/.local/state/mac-selftest/`.

Run it after booting a new kernel, before making that kernel the default, and after updating a patched package.

| Group | Covers |
| --- | --- |
| `log`, `kernel` | the kernel log is clean; which kernel runs |
| `gfx` | panel on the Intel GPU, discrete GPU asleep, backlight, panel link, framebuffer compression |
| `tb` | the Thunderbolt controller powers down when idle |
| `smc`, `bat` | SMC wake events, battery charge limit |
| `hib` | hibernation: swap file, the Wi-Fi driver fix, the standby policy |
| `wifi`, `bt` | Wi-Fi and Bluetooth up |
| `snd` | codec setup, speaker and microphone chains |
| `cam` | camera driver built for this kernel and loaded |
| `pkg`, `tuned` | patched packages installed, package C-states, power profiles |
| `sleep` | with `--suspend`: the cycle, and Wi-Fi, Bluetooth, GPU and log after it |

A check that fails is information, not a verdict: read the value next to it. The documentation page of the
corresponding problem says what the check looks at.
