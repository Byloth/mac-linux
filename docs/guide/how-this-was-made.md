# How this was made

## Method

The fixes come from two kinds of work.

**Measuring the machine under Linux.** Power states, register dumps, traces of what a driver does at suspend and
resume, recordings from the microphone and the camera, and a great many experiments that change one thing and
look at the result. The pages show these measurements, because they are what makes a cause believable.

**Reverse engineering how the hardware is meant to be driven.** Much of this hardware has no public
documentation: the audio codec's vendor registers, the graphics switch, the firmware's power methods, the
camera's signal processor. What a part expects was worked out from how it behaves and from how the machine's
original system drives it, studied for the purpose of interoperability. What is published here is the result of
that study in the form of original code and of descriptions of behaviour: registers, values, sequences, timings.
No code or binary of Apple's is reproduced; some tables of values are macOS's own, and the files that hold them say so.

Where a page relies on something that could only be learned that way, it says so, and where you can confirm it on your
own machine it says how.

## Written with an AI model

The investigation, the code and this documentation were produced by the machine's owner working with Claude, an
AI model made by Anthropic, over several months. The owner ran every privileged command, made the
decisions and judged the results on the real hardware; the model read code and logs, proposed and wrote the
changes, and wrote most of the text. Commits carry a `Co-Authored-By` trailer to say so.

This matters for how far to trust it: every fix was tested on the machine and the pages say how, but the
explanations are only as good as the evidence shown next to them. Where something is a hypothesis, it is
labelled as one.

## Licences

- Patches follow the licence of the project they modify (the kernel: GPL-2.0).
- Our own programs and scripts: GPL-2.0-or-later, stated in each file.
- This documentation: Creative Commons Attribution-ShareAlike 4.0 International.
