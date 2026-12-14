# Scripts

Scripts that do one job each. Everything else is installed by the `install.sh` next to it: each directory under
[`services/`](../services), [`gnome-shell-extensions/`](../gnome-shell-extensions), [`settings/`](../settings)
and [`drivers/facetimehd`](../drivers/facetimehd) has one, which performs the steps its README lists and takes
`--remove` to undo them. There is deliberately no script that installs everything.

| Script | What it does |
| --- | --- |
| [`hibernate-setup.sh`](hibernate-setup.sh) | Hibernation on Fedora, one step per sub-command: the swap file, the initramfs with resume support (and back), the power-off mode, a status. See [Hibernation](https://byloth.github.io/mac-linux/problems/hibernation-wifi-resume). |

Read a script's first lines before running it: they say what it changes and how to undo it. Scripts that touch
the boot say so in capitals.
