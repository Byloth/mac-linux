---
layout: home
hero:
  name: Linux on the MacBook Pro 15" (Mid 2015)
  text: Every problem, its cause, and the fix
  tagline: Fedora on a MacBookPro11,5, brought to the point where it behaves like the machine did under macOS. Patches, drivers and services, with instructions to build all of it yourself.
  actions:
    - theme: brand
      text: Read the introduction
      link: /guide/introduction
    - theme: alt
      text: Problems and fixes
      link: /problems/
    - theme: alt
      text: Risks and disclaimer
      link: /guide/disclaimer
features:
  - title: Explained, not just patched
    details: Each page gives the symptom, what was measured, the cause, the fix and a way to check it on your own machine.
  - title: Build it yourself
    details: Nothing here asks you to trust a binary. The patches are plain files against named upstream versions, with the steps to apply and build them.
  - title: One thing at a time
    details: No installer that changes everything at once. Each script does a single thing and says what, and each can be undone.
---

::: danger Read this before you run anything
This project changes the kernel, the boot path, firmware-controlled power switches and drivers of one specific
machine. A mistake can leave a system that does not boot, and some changes drive hardware outside what the
manufacturer's own software does. **There is no warranty of any kind, and you act at your own risk.** Keep a
bootable fallback, keep backups, and read [Risks and disclaimer](/guide/disclaimer) first.

Everything was developed and tested on **one** MacBookPro11,5. The MacBookPro11,4 shares most of the hardware but
has not been tested.
:::
