# GNOME Settings patches for 51.1

Base: gnome-control-center 51.1. Not yet rebased to 51.2.

Verified on: MacBookPro11,5.

| # | Subject | Other author |
| --- | --- | --- |
| [`0001`](0001-display-add-brightness-automatic-brightness-and-lear.patch) | display: add brightness, automatic brightness and learned brightness reset |  |
| [`0002`](0002-power-hide-the-ambient-light-switch-when-mac-autobri.patch) | power: hide the ambient light switch when mac-autobrightness is installed |  |
| [`0003`](0003-power-show-the-battery-s-charge-cycles.patch) | power: show the battery's charge cycles |  |
| [`0004`](0004-mouse-add-two-finger-scroll-and-pinch-speed-sliders.patch) | mouse: add two-finger scroll and pinch speed sliders |  |
| [`0005`](0005-po-Italian-translations-for-the-MacBookPro11-5-addit.patch) | po: Italian translations for the MacBookPro11,5 additions |  |
| [`0006`](0006-sound-add-the-MacBook-speakers-equalizer.patch) | sound: add the MacBook speakers' equalizer |  |
| [`0007`](0007-power-add-a-Battery-Usage-page.patch) | power: add a Battery Usage page |  |
| [`0008`](0008-wellbeing-show-the-screen-time-per-app.patch) | wellbeing: show the screen time per app |  |
| [`0009`](0009-background-add-the-automatic-light-dark-switch-of-ma.patch) | background: add the automatic light/dark switch of mac-daylight |  |
| [`0010`](0010-background-list-slideshows-among-the-custom-backgrou.patch) | background: list slideshows among the custom backgrounds |  |
| [`0011`](0011-power-show-the-battery-s-health.patch) | power: show the battery's health |  |

The rows these patches add to Settings talk to the services in `services/` and stay hidden when the
corresponding service or its settings schema (`io.github.byloth.mac-linux`) is not installed.
