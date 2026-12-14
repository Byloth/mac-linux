// SPDX-License-Identifier: GPL-2.0-or-later
// MacBookPro11,5.
//
// When a display goes away mutter moves its windows onto the remaining one (meta_window_update_for_monitors_changed:
// position scaled between the two monitor rectangles, size cut to fit); when the display returns the windows go back
// to it, but scaled again from where they had been pushed, and windows that never left can shift too. Here every
// window's frame rectangle is remembered per arrangement of displays (the list of monitor geometries) and put back
// when that arrangement returns. In memory only: it lasts for the session, like the windows.
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const RECORD_MS = 500;      // a window must rest this long before its place is recorded
const RESTORE_MS = 300;     // let mutter finish its own relocation first
const SETTLE_MS = 2000;     // moves seen this long after a change of arrangement are mutter's or ours, not the user's

const TYPES = [Meta.WindowType.NORMAL, Meta.WindowType.DIALOG, Meta.WindowType.UTILITY];

export default class MbpWindowMemory extends Extension {
    enable() {
        this._wins = new Map();         // MetaWindow -> {ids: [signal ids], places: Map(layout key -> place)}
        this._pending = new Set();
        this._recordId = 0;
        this._timers = new Set();
        this._frozen = false;
        this._key = this._layoutKey();
        this._createdId = global.display.connect('window-created', (_d, win) => this._track(win));
        this._monitorsId = Main.layoutManager.connect('monitors-changed', () => this._monitorsChanged());
        for (const actor of global.get_window_actors())
            this._track(actor.meta_window);
    }

    disable() {
        global.display.disconnect(this._createdId);
        Main.layoutManager.disconnect(this._monitorsId);
        for (const [win, t] of this._wins)
            t.ids.forEach(id => win.disconnect(id));
        if (this._recordId)
            GLib.source_remove(this._recordId);
        this._timers.forEach(id => GLib.source_remove(id));
        this._wins = this._pending = this._timers = null;
        this._recordId = 0;
    }

    _layoutKey() {
        const d = global.display, parts = [];
        for (let i = 0; i < d.get_n_monitors(); i++) {
            const g = d.get_monitor_geometry(i);
            parts.push(`${g.x},${g.y},${g.width}x${g.height}`);
        }
        return parts.join('|');
    }

    _later(ms, fn) {
        const id = GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
            this._timers.delete(id);
            fn();
            return GLib.SOURCE_REMOVE;
        });
        this._timers.add(id);
    }

    _track(win) {
        if (!win || this._wins.has(win) || !TYPES.includes(win.get_window_type()))
            return;
        const changed = () => this._touch(win);
        const ids = [
            win.connect('position-changed', changed),
            win.connect('size-changed', changed),
            win.connect('unmanaged', () => {
                this._wins.get(win)?.ids.forEach(id => win.disconnect(id));
                this._wins.delete(win);
                this._pending.delete(win);
            }),
        ];
        this._wins.set(win, {ids, places: new Map()});
        this._touch(win);
    }

    _touch(win) {
        if (this._frozen)
            return;
        this._pending.add(win);
        if (this._recordId)
            GLib.source_remove(this._recordId);
        this._recordId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, RECORD_MS, () => {
            this._recordId = 0;
            this._pending.forEach(w => this._record(w));
            this._pending.clear();
            return GLib.SOURCE_REMOVE;
        });
    }

    _record(win) {
        const t = this._wins.get(win);
        // the key is checked again: a move made by mutter for a new arrangement must not be filed under the old one
        if (!t || this._frozen || this._layoutKey() !== this._key)
            return;
        const r = win.get_frame_rect();
        t.places.set(this._key, {
            x: r.x, y: r.y, width: r.width, height: r.height,
            monitor: win.get_monitor(),
            maximized: win.is_maximized(),
            // fullscreen and tiled windows keep their state: only their monitor is restored
            free: !win.is_maximized() && !win.is_fullscreen() && win.get_maximize_flags() === 0 &&
                  win.get_tile_match() === null,
        });
    }

    _monitorsChanged() {
        // whatever moved just now was moved by mutter for the new arrangement: not a place to remember
        if (this._recordId) {
            GLib.source_remove(this._recordId);
            this._recordId = 0;
        }
        this._pending.clear();
        this._frozen = true;
        this._key = this._layoutKey();
        const key = this._key;
        this._later(RESTORE_MS, () => {
            if (this._key === key)
                this._restore(key);
        });
        this._later(SETTLE_MS, () => {
            if (this._key !== key)
                return;             // another change came meanwhile: its own timers take over
            this._frozen = false;
            for (const win of this._wins.keys())
                this._record(win);
        });
    }

    _restore(key) {
        const n = global.display.get_n_monitors();
        for (const [win, t] of this._wins) {
            const p = t.places.get(key);
            if (!p || p.monitor < 0 || p.monitor >= n)
                continue;
            if (win.is_fullscreen()) {
                if (win.get_monitor() !== p.monitor)
                    win.move_to_monitor(p.monitor);
                continue;
            }
            // the window goes back to the state it had in this arrangement: a window that was maximized on the
            // external display and was shrunk on the panel meanwhile is maximized there again, and the other way
            if (p.free && win.is_maximized())
                win.unmaximize();
            if (win.get_monitor() !== p.monitor)
                win.move_to_monitor(p.monitor);
            if (p.maximized && !win.is_maximized())
                win.maximize();
            else if (p.free && !win.is_maximized())
                win.move_resize_frame(false, p.x, p.y, p.width, p.height);
        }
    }
}
