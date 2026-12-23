# Internal microphone

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8 with the driver of patch `0033`
loaded as a module, PipeWire on Fedora 45 (December 2026).
The programs were revised on 23 December 2026 (robustness, idle CPU use); that revision was tested
against a private PipeWire without hardware and has not yet been listened to on the machine.

The internal microphone is a pair of digital capsules on the audio codec. On Linux applications get their raw
signal.

| Problem | Cause | Fix |
| --- | --- | --- |
| [A normal voice clips](#a-normal-voice-clips) | the codec's default gain | the service sets it |
| [Room and fan noise, uncorrected response](#noise-and-response) | nothing processes the signal | [`services/microphone`](https://github.com/Byloth/mac-linux/tree/main/services/microphone) |
| [A thump at the start of a recording](#a-thump-at-the-start-of-a-recording) | the converter powering up | kernel patch `0033` |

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

**Symptom.** A recording that starts after the microphone has been unused for a while began at full scale and
took up to a second to settle. One started within some ten seconds of the previous one was clean.

**What was found.** It depends on the codec having gone to sleep (after ten idle seconds), not on the
recording device having been closed. It is the capture converter's own power-up: pinned at full scale for some
50 ms, then an exponential decay, halving every 100 ms. Waking the codec in advance shortens it but does not
remove it.

A first fix, muting the converter while it settles and unmuting it afterwards, did not work reliably. What
macOS does was then measured on this machine: it powers the converter down too, and simply waits 600 ms between
powering the input and starting the stream, leaving the small step that remains to the high-pass filter of its
equaliser.

**Fix.** Kernel patch `0033` holds the start of a capture back until the codec has been awake for 600 ms. A
recording that follows another starts at once.

| Start of a recording after silence | |
| --- | --- |
| Before | full scale for 50 ms, then a second of decay |
| With the patch, raw | −24 dBFS, decaying |
| With the patch, through this service | peaks of −26 to −33 dBFS in the first 200 ms |
| macOS, as delivered to applications | −30 to −36 dBFS for under 10 ms |

A small click is still audible. Every further 100 ms of waiting would take about 6 dB off it; the value was
left at the one macOS uses.

## Check it

```sh
tests/mac-selftest.sh --only snd
pactl get-default-source          # mac_mic
```
