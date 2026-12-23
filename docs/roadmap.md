# Roadmap

What is planned for this repository. Nothing here is a promise of a date.

## In progress

- Rebasing the patches to the versions Fedora 45 ships now: kernel 7.3.10, mutter 51.2, GNOME Settings 51.2.1.

## Planned

- **A display connected at power-on**: the boot picture on the right screen at the right scale.
- **A small click at the start of a recording** after silence, the remainder of what used to be a full-scale
  thump; and occasional short clicks at play or pause that have not been pinned down.

- **Prior art and other systems**, problem by problem: a survey of other reports, workarounds and how other
  systems behave, where there is something documented to cite. The pages currently name only the work that was
  actually used.
- **Camera exposure** in ordinary indoor light, which is still darker than it should be. Measured since: macOS
  exposes for the detected face; the driver has to make the camera's processor do the same.
- **A switch for the microphone's noise reduction** in GNOME Settings.
- **Camera driver: rebase onto current upstream.** Our fork starts from facetimehd 0.7.0.1; upstream has since
  moved to 0.7.2 and has its own versions of several of our fixes. What remains ours (the power management above
  all) is to be rebased and offered upstream.
- **Sending the patches upstream**: the kernel's, and the ones to mutter, GNOME Shell, GNOME Settings, TuneD and
  malcontent.

- **More models**: a MacBook Air and an iMac of the same period, starting from what the existing work already
  covers and measuring the rest.

## Ideas

- Packages and a guided installation, once the manual path is documented and has been followed by someone other
  than the author.
- Checking what applies to the MacBookPro11,4, with the help of someone who owns one.
