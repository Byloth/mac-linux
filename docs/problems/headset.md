# Headset: microphone and buttons

<Badge type="tip" text="fixed" /> Verified on: MacBookPro11,5 · kernel 7.3.8 (December 2026), with two
headsets: a one-button one and Apple's three-button one.

**Symptom.** A headset with a microphone (a four-contact plug) is taken for plain headphones. Its microphone
cannot be selected and its buttons do nothing.

Everything here is kernel patch `0031` (`ALSA: hda/cs420x: headset microphone and buttons on the
MacBookPro11,4/11,5`), plus two small adjustments in the [microphone service](https://github.com/Byloth/mac-linux/tree/main/services/microphone).

## Detecting what was plugged in

**Cause.** The socket's microphone contact has no presence detection of its own, which is the only kind the
generic audio code understands. The codec (a Cirrus CS4208) has its own mechanism instead: after the headphone
contact reports a plug, the driver starts a detection cycle through a vendor register, and the codec answers
with what it found: headphones, or a headset in one of the two wirings that exist. Linux never started that
cycle.

**Fix.** The driver now runs the cycle on every plug, with the settings macOS uses on this machine, and when
the answer is "headset" it tells the generic code that a microphone is present; the capture then switches to
it by itself, and back when it is unplugged. The codec is kept awake only while a headset is in.

**The two wirings.** Headsets come with the microphone and ground contacts in one of two orders (CTIA and
OMTP), and the board has two switches to connect them either way. Which of the codec's two "headset" answers
means which had to be established by experiment: with an ordinary CTIA headset the codec answers "type 0", and
only with the switches in the corresponding position does a recording contain a voice; in the other it is
hiss. An OMTP headset was never available to test the other case.

## The buttons

The codec decodes the remote by itself, including the tone that Apple's three-button remotes send for the
volume buttons, and reports presses and releases. The patch forwards them as the standard keys: centre is
play/pause, the other two volume up and down. Holding a volume button repeats.

## The microphone that recorded silence

**Symptom.** With everything detected and the capture switch on, recordings were digital silence, until the
switch was turned off and on again.

**What was found.** The converter used for the external microphone read back as muted, while the mixer
believed it unmuted. Two fixes on the theory "the setting is lost while the part sleeps" failed. The second,
which rewrote all three of the converter's input settings in turn, failed in a way that gave it away: all
three always read back the same value.

**Cause.** That converter declares an input amplifier per input and has **one**. The generic code unmutes the
input in use and then mutes the others, which here are the same amplifier: the last write wins, the converter
ends up muted, and the mixer's record says otherwise so it never corrects it. The stock driver never uses that
converter, so the fault does not show there. Igor Chicherin had described the same cause two months earlier, in the
headset patch of [mbp11-3-sound](https://github.com/IgorChicherin/mbp11-3-sound); his fix is one line
(`single_adc_amp`).

**Fix.** After the generic code is done, and whenever a recording starts, the driver writes the setting of
the input in use once more.

## Level and equaliser

The microphone service sets the socket's boost so that a headset comes out at about the level of the internal
microphone (measured: −33 dBFS speech with one headset, −37 with the other, no clipping), and switches off
the internal capsules' calibration cuts while a headset microphone is the input; the noise reduction stays.

That automatic switch was verified only in one direction so far, and how the headset microphones sound has
not been judged by ear.

## Check it

Plug a headset in: `journalctl -k | grep -i headset` shows the detection, GNOME's input switches to the
headset microphone, and the centre button pauses a player.
