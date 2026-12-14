# Roadmap

What is planned for this repository. Nothing here is a promise of a date.

## In progress

- **Microphone start-up thump.** The first second of a recording made after the audio codec has been asleep
  starts at full scale and decays. A fix in the codec driver exists and is being tested.
- **Keyboard backlight.** Following the ambient light and going out when idle, with fades. Working with
  provisional numbers; the thresholds are to be replaced with measured ones.

## Planned

- **Documentation of everything already fixed**, one page per problem (suspend, discrete GPU, idle power,
  Thunderbolt, speakers, microphone, camera, headset, hibernation, and the smaller ones).
- **Build guides** for each patched component, written so that they can be followed by hand or handed to a
  model.
- **Prior art and other systems**, problem by problem, where there is something documented to cite.
- **Camera exposure** in ordinary indoor light, which is still darker than it should be.
- **A switch for the microphone's noise reduction** in GNOME Settings.
- **Camera driver: rebase onto current upstream.** Our fork starts from facetimehd 0.7.0.1; upstream has since
  moved to 0.7.2 and has its own versions of several of our fixes. What remains ours (the power management above
  all) is to be rebased and offered upstream.
- **Sending the kernel patches upstream.**

- **More models**: a MacBook Air and an iMac of the same period, starting from what the existing work already
  covers and measuring the rest.

## Ideas

- Packages and a guided installation, once the manual path is documented and has been followed by someone other
  than the author.
- Checking what applies to the MacBookPro11,4, with the help of someone who owns one.
