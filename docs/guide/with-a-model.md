# Doing it with an AI model

This project was itself made by a person working with an AI model (see [How this was made](./how-this-was-made)),
and you can use one to apply it: to build the kernel for your Fedora version, to install a service, to carry a
patch to a newer kernel, or just to explain a page to you.

It works well under one condition: **the model follows rules, and you stay in charge of the machine.** The
repository contains a file written for that purpose, [`AGENTS.md`](https://github.com/Byloth/mac-linux/blob/main/AGENTS.md).
It is addressed to the model and holds the rules this project was developed under.

## How to start

Give the model the repository and point it at the file. With a coding agent running on the Mac itself:

```text
Clone https://github.com/Byloth/mac-linux and read AGENTS.md first.
I have a <your model, from: cat /sys/class/dmi/id/product_name> with <distribution and version>.
I want <one thing: for example, the patched kernel built from source for my current kernel version>.
Follow the rules in AGENTS.md: ask me before any change to the boot, explain each command that needs
root, one step at a time, and show me how you verified each step.
```

## What to insist on

- **One thing at a time.** Ask for the kernel, verify it, then ask for the next thing.
- **You run the privileged commands**, after the model has explained them. It is slower and it is the point.
- **A way back before every boot change**: make the model show you that another kernel entry is installed.
- **Proof, not reassurance.** "It works" should come with the command that shows it and its output. The
  self-test in `tests/` exists for this.
- **Stop when reality and the documentation disagree.** A patch that does not apply to your kernel version
  needs understanding, not force.

## What a model cannot do for you

It cannot see your screen go black, hear your speakers or feel the machine get warm. Many of the problems
documented here were only found because a person reported what a log could not show. Tell it what you observe,
precisely, and expect it to ask.

It can also be wrong with great confidence. The pages on this site record several conclusions that turned out
to be mistaken and how they were caught; a model working on your machine will make some of its own.
