// SPDX-License-Identifier: GPL-2.0-or-later
// MacBookPro11,5.
//
// GNOME Shell 50 and 51 (misc/brightnessManager.js, same _sync logic): when the backlight changes outside the Shell (mutter's
// SetBacklight, i.e. mac-autobrightness), _sync() updates the per-monitor scales but not the global scale.
// The quick settings slider and the brightness keys work on the global scale: they keep the old value and
// the first key press jumps back to it. Here, after an external change, the global scale follows the maximum
// of the monitor scales, as the Shell does when a monitor scale changes, without an OSD and without
// reporting it as a user change.
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class MbpBrightnessSync extends Extension {
    enable() {
        const mgr = Main.brightnessManager;
        if (!mgr || typeof mgr._sync !== 'function') {
            console.warn(`${this.uuid}: this Shell's brightness manager has no _sync(): nothing to do`);
            return;
        }
        const origSync = Object.getPrototypeOf(mgr)._sync;
        this._mgr = mgr;

        mgr._sync = function (...args) {
            const scales = [...this._monitorScales.values()];
            // external change: a backlight no longer has the value the Shell wrote
            const external = !this._inhibitUpdates && scales.some(s => {
                const [b] = s._getBacklights();
                return b && b.brightness !== s._currentBacklightBrightness;
            });
            origSync.apply(this, args);
            if (!external || !this._globalScale || this._inhibitUpdates || scales.length === 0)
                return;
            const max = Math.max(...scales.map(s => s.value));
            this._inhibitUpdates = true;
            try {
                if (max > 0.01)
                    scales.forEach(s => s.updateScaleFactor(max));
                this._globalScale.value = max;
            } finally {
                this._inhibitUpdates = false;
            }
        };
        mgr._sync({showOSD: false});
    }

    // Runs on the lock screen too (session mode unlock-dialog): the light goes on changing the backlight there, and
    // the brightness keys work there as well.
    disable() {
        if (this._mgr)
            delete this._mgr._sync;     // back to the original method (prototype)
        this._mgr = null;
    }
}
