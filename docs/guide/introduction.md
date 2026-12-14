# Introduction

This site documents what it takes to make Linux run properly on Intel Macs of the 2013–2015 generation, the
ones without a T2 chip. It starts with the **MacBook Pro 15" (Mid 2015), model `MacBookPro11,5`**: Haswell i7,
Intel Iris Pro plus an AMD Radeon R9 M370X behind Apple's graphics switch, Cirrus CS4208 audio, Broadcom BCM43602
Wi-Fi, Thunderbolt 2 and the FaceTime HD camera. Other models of the period share many of these parts; see
[Supported models](/models/) for what has actually been tested.

The work was done on Fedora with GNOME. The kernel patches and the drivers do not depend on the distribution;
the changes to GNOME need GNOME; the build and installation steps are written for Fedora and say so.

Out of the box most of it works and a good part does not, or not well: suspend, the discrete GPU, idle power,
the speakers, the camera's picture, the headset microphone, hibernation. Each of those has a page under
[Problems and fixes](/problems/) that follows the same outline:

- **Symptom**: what you see.
- **What was found**: the measurements and the reasoning that led to the cause, including the wrong turns that
  taught something.
- **Cause**.
- **Fix**: what was changed, where the code is in the repository, and why it is shaped that way.
- **Check it**: how to tell that it works on your machine.

Where it is known, a page also says whether the problem had been reported or solved elsewhere and how other
systems handle the same hardware. Where it is not known, the page says nothing about it.

## What is in the repository

| Directory | Contents |
| --- | --- |
| `patches/` | Patches against named upstream versions: the kernel, mutter, GNOME Shell, GNOME Settings |
| `packaging/` | Scripts that produce the patched source packages from the distribution's own (Fedora) |
| `drivers/` | Out-of-tree drivers (the FaceTime HD camera) |
| `services/` | Small programs that run in the user's session or as system hooks: speakers, microphone, brightness, keyboard backlight, standby |
| `scripts/` | One script per job, each documented at its top; none of them installs "everything" |
| `models/` | Data that belongs to one model only (speaker tuning, microphone calibration) |
| `tests/` | A self-test that checks, feature by feature, that the fixes are in place and working |
| `docs/` | This site |

## What is not in the repository

- **Nothing of Apple's.** No firmware, no binaries, no tables copied from the machine. Where a fix needs a file
  that only your own Mac can provide (the camera's firmware, for example), the page explains how to obtain it
  from your own installation.
- **No installer for the whole thing.** Applying a fix is a decision, taken one at a time.

## Versions

Every page states the versions it was verified on. Patches are kept per upstream version; when upstream moves,
they are rebased and the page is updated, or it says that it has not been yet.

## Prebuilt packages

The author's own builds of the patched packages exist in a public COPR repository and are what runs on the
machine this was developed on. They are mentioned where relevant as a convenience, never as the only way: each
page gives the steps to build the same thing from source.
