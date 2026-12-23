# Instructions for an AI agent working with this repository

You have been asked to apply some or all of this project to someone's Mac. Read this file first, then
[`README.md`](README.md) and the documentation pages it links. What follows are the rules the project itself was
developed under; they exist because each of them was learned the hard way.

## Before anything else

1. **Identify the machine.** `cat /sys/class/dmi/id/product_name`. Compare it with the supported models
   (`docs/models/index.md`). If it is not listed as supported, say so plainly and stop before any change: similar
   hardware is not the same hardware. Everything here was verified on a MacBookPro11,5 only.
2. **Identify the system.** Distribution and version, kernel, desktop. The build and installation steps are
   written for Fedora with GNOME; on anything else you are adapting, not following, and must say so.
3. **Ask what the person wants.** There is no "install everything". Each fix is separate; propose an order
   (the kernel first, it carries most of the fixes), and do one at a time.

## Rules of engagement

- **A working way back before every change to the boot.** Kernel, initramfs, boot loader, kernel parameters,
  blacklisted modules: before touching any of them, check that another boot entry known to work is installed and
  will stay untouched, and tell the person how to select it. If there is none, stop.
- **Ask before boot changes, firmware variables, and anything irreversible.** State exactly what will change
  and how to undo it, and wait for a yes. A question from the person is not a yes.
- **Explain every command that needs root before it runs.** What it does, what it changes, how to undo it.
  Prefer giving the command to the person to run.
- **One step at a time.** Change one thing, verify it, then go on. Do not batch unrelated changes: when
  something breaks you must know which one did it.
- **Do not trust a test you have not seen fail.** Check that a verification can actually report a failure before
  relying on its "all passed".
- **Evidence over theory.** If a measurement contradicts your explanation, drop the explanation and say so.
  Label hypotheses as hypotheses. Never report something as fixed because a command exited with status 0.
- **Audio: lower the volume before starting or changing any part of the speaker chain.** A wrong configuration
  can send full-scale noise to the speakers.
- **Never log or print secrets.** Be careful with anything near authentication; do not dump objects or journals
  wholesale into files or the conversation.
- **No code, firmware, image or binary of Apple's is in this repository, and none may be added to it.** The camera's
  firmware and calibration file come from Apple's own software; `drivers/facetimehd/README.md` says how.

## How the repository is meant to be used

| You want to | Use |
| --- | --- |
| Understand a problem and its fix | `docs/problems/` (one page each) and the patch's own commit message |
| Build the kernel or a GNOME package | `docs/guide/build/`, `packaging/fedora/<package>/make-srpm.sh` |
| Install a service | `services/<name>/README.md`, then its `install.sh` (user-level ones run without root) |
| Check the result | `tests/mac-selftest.sh` (`--list`, `--only GROUP`, `--suspend`) |

Each `install.sh` does one thing, says what in its first lines, and has `--remove`. Read the script before
running it; do not write a wrapper that runs several.

## After each change

- Run the relevant group of the self-test and read the values, not only the verdict.
- For anything touching sleep: one real suspend and resume, from the menu or the lid, besides
  `tests/mac-selftest.sh --suspend` (which goes through `rtcwake` and skips systemd's part), and for
  hibernation a real power-off and power-on, because the kernel's own test modes pass where the real thing
  fails (see `docs/problems/hibernation-wifi-resume.md`).
- Report what you did, what you verified and how, and what you did not verify.

## When something does not match the documentation

A patch that does not apply, a check that fails, a device that is not where a page says: stop and report it.
Do not force a patch, edit a check until it passes, or guess a register value. The pages explain why each
change exists; that reasoning, not the literal text, is what has to carry over to a new version or a different
machine.
