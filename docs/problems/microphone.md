# Internal microphone

<Badge type="tip" text="fixed" /> <Badge type="warning" text="one problem open" /> Verified on: MacBookPro11,5
· kernel 7.3.8, PipeWire on Fedora 45 (December 2026).

The internal microphone is a pair of digital capsules on the audio codec. On Linux applications get their raw
signal.

| Problem | Cause | Fix |
| --- | --- | --- |
| [A normal voice clips](#a-normal-voice-clips) | the codec's default gain | the service sets it |
| [Room and fan noise, uncorrected response](#noise-and-response) | nothing processes the signal | [`services/microphone`](https://github.com/Byloth/mac-linux/tree/main/services/microphone) |
| [A thump at the start of a recording](#a-thump-at-the-start-of-a-recording) | the converter powering up | **open**, a kernel fix is being tested |

For a headset's microphone see [Headset](./headset).

## A normal voice clips

**Measured.** With the codec's default capture gain (+12 dB) a voice at video-call distance recorded at
−16 dBFS with thousands of clipped samples. macOS hands applications the same voice at about −40 dBFS. The
capsules themselves are fine: voice against noise is the same on both systems, within 2 dB.

**Fix.** The service sets the codec's capture gain to 0 dB when it starts. The gain has to be lowered in the
codec: PipeWire's own volume for this device is applied afterwards and cannot prevent clipping.

## Noise and response

macOS processes this microphone before applications see it: a calibration equaliser for the capsules, and a
reduction of steady noise (fans, room) that measured at 19 dB on this machine.

**Fix.** A user service runs the same two steps on PipeWire: the calibration equaliser (five cuts between
200 Hz and 3 kHz, a high-pass at 80 Hz; this model's data), then PipeWire's WebRTC noise suppression. The
result appears as a second input, "Internal microphone (noise reduction)", which becomes the default; choosing
the raw one turns the processing off.

**Measured.** Room noise 16 to 20 dB lower, the voice's level unchanged within 0.5 dB, no audible artefacts
on speech.

Two things were checked and found unnecessary:

- **A beamformer.** The capsules sit one behind the other, 12 mm apart, and beamforming looked like the thing
  to do with them. Measured, it made the result worse (voice against noise 19 dB instead of 27), and the
  spectrum macOS delivers matches the plain signal, not a beam.
- **Echo cancellation.** The first version of the chain listened to the output as an echo reference, which
  made the microphone open, and the privacy indicator light up, whenever anything played. Removed: browsers
  and call applications do their own.

An occasional "toc" on hard consonants is in the raw signal and equally in recordings made on macOS: acoustic,
not a fault.

## A thump at the start of a recording

<Badge type="warning" text="open" />

**Symptom.** A recording that starts after the microphone has been unused for a while begins at full scale
and takes up to a second to settle. One started within some ten seconds of the previous one is clean.

**What was found.** It depends on the codec having gone to sleep (after ten idle seconds), not on the
recording device having been closed. It is the capture converter's own power-up: pinned at full scale for
some 50 ms, then an exponential decay, halving every 100 ms. Waking the codec in advance shortens it but does
not remove it. If the converter is kept muted while it starts, it settles silently, and unmuting it after
about a second gives a clean signal from the first sample.

**State.** A change to the codec driver that does exactly that, mute at start and unmute after the settling
time, is written and not yet tested; it is not among the published patches. Until then the noise suppression
reduces the thump considerably but the first instant of a recording is not clean.

## Check it

```sh
tests/mac-selftest.sh --only snd
pactl get-default-source          # mac_mic
```
