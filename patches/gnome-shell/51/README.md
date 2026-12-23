# GNOME Shell patches for 51

Base: GNOME Shell 51.1; they apply unchanged to 51.2, where `0001` is redundant: the fix is upstream
([!4512](https://gitlab.gnome.org/GNOME/gnome-shell/-/merge_requests/4512)).

Verified on: MacBookPro11,5.

| # | Subject | Other author |
| --- | --- | --- |
| [`0001`](0001-authPrompt-Allow-selecting-the-mechanism-while-only-.patch) | authPrompt: Allow selecting the mechanism while only a preemptive answer is pending |  |
| [`0002`](0002-loginDialog-unlockDialog-Don-t-restore-a-mechanism-t.patch) | loginDialog, unlockDialog: Don't restore a mechanism that was never selected |  |
| [`0003`](0003-systemActions-Add-a-hibernate-action.patch) | systemActions: Add a hibernate action |  |
