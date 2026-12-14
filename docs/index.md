---
layout: home
hero:
  name: Linux on Intel Macs
  text: Every problem, its cause, and the fix
  tagline: Macs of the 2013–2015 generation, starting with the MacBook Pro 15" (Mid 2015), brought to the point where they behave like they did under macOS. Patches, drivers and services, with instructions to build all of it yourself.
  actions:
    - theme: brand
      text: Read the introduction
      link: /guide/introduction
    - theme: alt
      text: Where to start
      link: /guide/where-to-start
    - theme: alt
      text: Supported models
      link: /models/
    - theme: alt
      text: Problems and fixes
      link: /problems/
features:
  - title: Explained, not just patched
    details: Each page gives the symptom, what was measured, the cause, the fix and a way to check it on your own machine.
  - title: Build it yourself
    details: Nothing here asks you to trust a binary. The patches are plain files against named upstream versions, with the steps to apply and build them.
  - title: One thing at a time
    details: No installer that changes everything at once. Each script does a single thing and says what, and each can be undone.
---

::: danger Read this before you run anything
This project changes the kernel, the boot path, firmware-controlled power switches and drivers of specific
machines. A mistake can leave a system that does not boot, and some changes drive hardware outside what the
manufacturer's own software does. **There is no warranty of any kind, and you act at your own risk.** Keep a
bootable fallback, keep backups, and read [Risks and disclaimer](/guide/disclaimer) first.

Every fix was developed and tested on the machines listed under [Supported models](/models/), and only there.
:::

::: info Which Macs
Intel Macs **without** a T2 chip, from the 2013–2015 generation. For Macs with a T2 chip (2018–2020) see
[t2linux](https://t2linux.org/); for Apple Silicon see [Asahi Linux](https://asahilinux.org/).
:::
