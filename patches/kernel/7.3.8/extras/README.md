# Extras: not fixes for this hardware

Applied after the numbered series by the default form of `packaging/fedora/kernel/make-srpm.sh`, and left out
with `PLAIN=1`. They are here so that the prebuilt kernel can be reproduced exactly, not because a Mac needs
them.

| Patch | What | From |
| --- | --- | --- |
| `0100-sched-BORE-…` | The BORE scheduler (better interactivity under load) | Masahito Suzuki's BORE, as packaged in [CachyOS/kernel-patches](https://github.com/CachyOS/kernel-patches) (`7.3/sched/0001-bore-cachy.patch`), with two hunks adapted to a tree without the CachyOS base patch |

It keeps its authors' headers and sign-offs.
