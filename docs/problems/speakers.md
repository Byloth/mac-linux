# Speakers and headphones

<Badge type="tip" text="fixed" /> <Badge type="warning" text="tuned to one model" /> Verified on:
MacBookPro11,5 · kernel 7.3.8 with the driver of patch `0033` loaded as a module, PipeWire on Fedora 45 (December 2026).
The programs were revised on 23 December 2026 (robustness, idle CPU use); that revision was tested
against a private PipeWire without hardware and has not yet been listened to on the machine.

**Symptom.** The built-in speakers sound thin and harsh, with no bass to speak of.

The machine has four speakers, two tweeters and two woofers, on two outputs of its audio codec (a Cirrus
CS4208). Linux sends the same full-range stereo signal to both pairs and applies no correction. macOS on this
machine runs them as a two-way system: a crossover at about 3 kHz, an equalisation for each pair, and dynamics
processing that restores the level the equalisation takes away.

| Problem | Cause | Fix |
| --- | --- | --- |
| [The woofers cannot be driven separately](#driving-the-two-pairs-separately) | the codec plays only two-channel streams | kernel patches `0013`, `0014` |
| [No crossover, no correction](#the-processing) | nothing applies it | [`services/speakers`](https://github.com/Byloth/mac-linux/tree/main/services/speakers) |
| [The first volume steps are almost silent](#volume) | volume applied before the processing, with another curve | the service sets the codec's volume |
| [Thump at the start, clicks, noise](#thump-clicks-and-noise) | the amplifier enabled before the converters; the audio graph pausing | kernel patch `0033`, PipeWire settings |
| [Headphones](#headphones) | several | the service |

::: warning One model
The equalisation is this model's ([`models/macbookpro11-5/speakers-eq.json`](https://github.com/Byloth/mac-linux/tree/main/models)).
The kernel patches and the structure apply to other Macs with the same codec; the numbers do not.
:::

A note on expectations, since it cost a day here: the sound remembered from macOS as "the good one" turned out
to come from a third-party equaliser installed there. With that bypassed, macOS plays through the processing
described on this page, and that is what is reproduced.

## Driving the two pairs separately

**Symptom.** The obvious way, a four-channel output with the tweeters on two channels and the woofers on the
other two, is silent: nothing comes out of any speaker, although every setting of the codec is as it should
be.

**Cause.** Found by Igor Chicherin on the MacBookPro11,3, which has the same codec: its converters play
nothing while their stream is declared as having more than two channels, and with a two-channel stream they
only play its first two. One multi-channel stream therefore cannot feed the two pairs different signals. Two
separate stereo streams at once do work.

There was a second obstacle: this model's codec was not in the driver's table of Macs, so it got a default
setup, and for a few kernel releases a newly added entry for another Mac matched it by mistake.

**Fix.**

- Kernel patch `0013`, by Igor Chicherin: a module option, `split_speakers`, that gives the second pair its
  own playback device. The first device is then the tweeters (and the headphone socket), the new one the
  woofers.
- Kernel patch `0014`: an entry for this model's codec selecting the right setup.
- `options snd_hda_codec_cs420x split_speakers=1` in `/etc/modprobe.d/`.

Verified by ear (one device is treble only, the other has the body) and with the microphone: through the
finished chain a 150 Hz tone comes out some 20 dB louder than the tweeters alone can play it.

## The processing

A user service builds the chain on PipeWire and presents one ordinary stereo output, "MacBook speakers". The
structure, one four-channel stream feeding both devices on a common clock, follows
[IgorChicherin/mbp11-3-sound](https://github.com/IgorChicherin/mbp11-3-sound).

```
music preset (optional) → common equaliser → loudness compressor → dynamic high shelf
    ├─ tweeters: high-pass ≈ 3 kHz → equaliser → soft limiter → device 0
    └─ woofers:  low-pass ≈ 3 kHz → 2-sample delay → soft limiter → device 2
```

- **Equalisation.** The filters and their parameters are the ones macOS uses on this machine. By themselves
  they mostly cut: the woofers' band peaks at 200 Hz and is 15 dB down at 100 Hz, the midrange is cut by some
  15 dB. One conversion is needed: the two systems define a filter's Q differently
  (`Q_pipewire = 1 / (2·sinh(1 / (2·Q)))`).
- **Loudness compressor.** A fixed 8 dB of gain, and quiet material raised further at a 2:1 ratio. Built with
  an LSP plugin. Measured against the target curve with a sine at four levels: within 2 dB.
- **Dynamic high shelf.** Above 800 Hz: 2 dB of boost on quiet content, gentle compression on loud. Also an
  LSP plugin; its static curve was measured to match the target within 0.1 dB.
- **Soft limiter** on each of the four paths, and the woofers delayed by two samples.

The whole chain costs about 5 % of an audio period of one core.

Not reproduced: a set of dynamic notch filters, a small boost at low volume, and some details of how the
compressor's gain recovers.

**Music presets.** On top of the correction, optionally, a ten-band equaliser with 22 presets, "Small
Speakers" being the default. The preset and an on/off switch are in GNOME Settings under Sound, through the
[gnome-control-center patches](https://github.com/Byloth/mac-linux/tree/main/patches/gnome-control-center), or
`mac-speakers preset NAME`.

**One output in the list.** The codec's raw devices are hidden; GNOME shows the speakers, the digital output
and the microphone. Because nothing else then handles the mixer, the service sets it, including the automatic
muting of the speakers when headphones are in.

## Volume

**Symptom.** The first steps of the volume slider were almost silent.

**Cause.** The volume was being applied by software at the *input* of the chain, on a cubic curve. So the
compressor saw a quieter signal and raised it again, partly undoing the volume; and the curve was not the one
the hardware expects. macOS applies the volume in the codec, after the processing, with the 128 half-decibel
steps of the codec's own attenuator, at step `round(127·√v)` for a slider position `v`.

**Fix.** The service keeps the chain's input at full level and sets the codec's attenuator from the slider
with that formula.

Loudness measured with a phone's sound-level application at 30 cm, pink noise, equaliser off on both:

| Volume | macOS | Linux |
| --- | --- | --- |
| 100 % | 83.5 dB | 82 dB |
| 50 % | 66.5 dB | 62 dB |
| 25 % | 55.5 dB | 46 dB |

Equal at full volume, within the meter's precision; quieter at low volume. Part of the difference is probably
the low-volume boost that was not reproduced; the rest is unexplained. It was judged good enough and left.

## Thump, clicks and noise

**A thump when playback starts after a silence.** The codec is powered down after ten idle seconds, and the
first sound after that started with a light thump. With the codec never powered down it was gone, so it is the
wake-up itself. (An earlier version of this page blamed audio starting in the middle of a wave. That was wrong.)

The driver used to enable the speaker amplifier the moment the codec woke, with the converters still powered
down; they then came up straight into a live amplifier. macOS powers the codec down too, after thirty seconds,
and is silent on this machine; its order, measured there, is: power the output path, wait 75 ms, enable the
amplifier, wait 12 ms, start the stream. Kernel patch `0033` does the same, and switches the amplifier off the
same way when the outputs close.

One thing had to go with it, found the hard way. A converter normally keeps its stream settings while the audio
device is closed, and a device reopened within the ten seconds simply restarts. After a start made in the new
order, such a restart made both speaker pairs play loud noise in place of the music, until the device was
closed again. The noise is not in what PipeWire sends, and nothing that can be read back from the codec differs
between the two cases. With the stream settings released at every close and written again at every start, it
does not happen: fifteen starts out of fifteen clean in the five situations where it used to appear. Why the
converters behave so is not known.

Headphones are a different matter: macOS itself is not silent there (a faint sound at a cold start, a clear
click when the codec powers down), and nothing was changed.

::: warning If you experiment with this driver
Do not judge its sound after swapping the codec driver module at run time. Re-initialising a codec that was
not reset produced the same loud noise by itself, with unmodified code, and cost a day here. Install the module
and reboot.
:::

**A click when playback stops and starts.** Worse at high volume, at every pause and resume of a video. With
the last stream paused, PipeWire pauses the chain's nodes at once and whatever was in flight is cut short; if
the graph keeps running, the stop is smooth. Fixed with `node.pause-on-idle = false` on the chain's nodes; the
devices still close five seconds later. Occasional short clicks at play or pause remain and have not been
pinned down; music cut or resumed in mid-wave clicks on macOS as well.

**A click when the microphone opens during playback.** Opening a capture made its device the clock master of
the whole graph and changed the period size under the playing audio. Fixed in the
[microphone's configuration](https://github.com/Byloth/mac-linux/tree/main/services/microphone): the playback
device stays master, and the period is capped.

::: danger Lower the volume before experimenting
One of the configurations tried during this sent full-scale noise to the speakers at maximum volume. Before
starting an untested audio configuration, lower the output volume.
:::

**Outputs gone after a quick logout and login.** PipeWire restarts, and the service kept running with dead
connections. It is now tied to PipeWire's service and rebuilds its output when it is missing.

**A red light in the headphone socket.** The optical digital output shares the socket, and its transmitter was
lit whenever the codec was awake. The service now switches it on only while something plays to the digital
output, as macOS does.

## Headphones

The headphone socket shares its codec output with the tweeters, so the same chain has to serve both.

- **Headphones got the tweeter band only.** For a month the service's test for "headphones plugged" never
  succeeded (a query to the mixer that needed one more argument), so headphones received everything above
  3 kHz and nothing else. Fixed.
- **Plugging in interrupted the music.** The chain used to be rebuilt on every plug and unplug. It is now one
  graph with a selector, switched live: no gap.
- **Unplugging pauses the players**, as one expects, through the standard media player interface.
- **Separate volume and equaliser.** Headphones and speakers each remember their own volume, and the music
  equaliser is off by default on headphones.

The speaker correction is never applied to headphones. External outputs (HDMI, DisplayPort, the digital
output) get no equaliser at all.

## Check it

```sh
tests/mac-selftest.sh --only snd
```
