// SPDX-License-Identifier: GPL-2.0-or-later
// MacBookPro11,5.
//
// GNOME Wellbeing shows the daily screen time from malcontent-timerd, where GNOME Shell records the active periods
// of the login session (record type "login-session"). malcontent also accepts per-app records (record type "app",
// identifier = application ID), but nothing writes them. This extension does: it records which app has the focused
// window while the user is active, with the same notion of "active" as the Shell (logind: user state "active",
// no idle hint, not preparing for sleep), and the screen not locked (extensions are disabled on the lock screen,
// which closes and sends the current period). Periods are sent every 5 minutes and when the extension is disabled.
// Failed sends are kept and retried at the next flush.
// Apps whose ID is not a valid application ID (e.g. "code" from code.desktop) cannot be recorded by malcontent
// and are skipped.

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Shell from 'gi://Shell';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const FLUSH_INTERVAL_S = 300;
const MIN_PERIOD_S = 1;
const MAX_QUEUE = 500;

const nowSecs = () => Math.floor(GLib.get_real_time() / 1e6);

function appId(app) {
    const id = app?.get_id()?.replace(/\.desktop$/, '') ?? null;
    return id && Gio.Application.id_is_valid(id) ? id : null;
}

export default class MbpAppUsage extends Extension {
    enable() {
        this._queue = [];
        this._current = null;       // {id, startSecs}
        this._active = false;
        this._tracker = Shell.WindowTracker.get_default();
        this._tracker.connectObject('notify::focus-app', () => this._update(), this);

        // malcontent-timerd is D-Bus activated and exits when idle: the calls start it (asynchronously), building the
        // proxy must not, or the Shell would stand still until it is up at every login and unlock
        this._timer = Gio.DBusProxy.new_for_bus_sync(Gio.BusType.SYSTEM, Gio.DBusProxyFlags.DO_NOT_LOAD_PROPERTIES |
            Gio.DBusProxyFlags.DO_NOT_CONNECT_SIGNALS |
            Gio.DBusProxyFlags.DO_NOT_AUTO_START_AT_CONSTRUCTION, null,
            'org.freedesktop.MalcontentTimer1', '/org/freedesktop/MalcontentTimer1',
            'org.freedesktop.MalcontentTimer1.Child', null);
        this._loginUser = Gio.DBusProxy.new_for_bus_sync(Gio.BusType.SYSTEM, Gio.DBusProxyFlags.NONE, null,
            'org.freedesktop.login1', '/org/freedesktop/login1/user/self', 'org.freedesktop.login1.User', null);
        this._loginUser.connectObject('g-properties-changed', () => this._update(), this);
        this._manager = Gio.DBusProxy.new_for_bus_sync(Gio.BusType.SYSTEM, Gio.DBusProxyFlags.NONE, null,
            'org.freedesktop.login1', '/org/freedesktop/login1', 'org.freedesktop.login1.Manager', null);
        this._manager.connectObject('g-signal', (p, sender, signal, params) => {
            if (signal === 'PrepareForSleep') {
                this._sleeping = params.deepUnpack()[0];
                this._update();
            }
        }, this);
        this._sleeping = false;

        this._flushId = GLib.timeout_add_seconds(GLib.PRIORITY_LOW, FLUSH_INTERVAL_S, () => {
            this._split();
            this._flush();
            return GLib.SOURCE_CONTINUE;
        });
        this._update();
    }

    disable() {
        GLib.source_remove(this._flushId);
        this._tracker.disconnectObject(this);
        this._loginUser.disconnectObject(this);
        this._manager.disconnectObject(this);
        this._close(nowSecs());
        this._flush();
        this._tracker = this._loginUser = this._manager = null;
    }

    _isActive() {
        const state = this._loginUser.get_cached_property('State')?.unpack();
        const idle = this._loginUser.get_cached_property('IdleHint')?.unpack();
        return state === 'active' && !idle && !this._sleeping;
    }

    // close the current period at t and queue it
    _close(t) {
        const c = this._current;
        this._current = null;
        if (c && t - c.startSecs >= MIN_PERIOD_S) {
            this._queue.push([c.startSecs, t, 'app', c.id]);
            if (this._queue.length > MAX_QUEUE)
                this._queue.shift();
        }
    }

    _update() {
        const t = nowSecs();
        const id = this._isActive() ? appId(this._tracker.focus_app) : null;
        if (this._current?.id === id)
            return;
        this._close(t);
        if (id)
            this._current = {id, startSecs: t};
    }

    // the current period is sent in pieces, so a crash or power loss loses at most one flush interval
    _split() {
        if (!this._current)
            return;
        const {id} = this._current;
        const t = nowSecs();
        this._close(t);
        this._current = {id, startSecs: t};
    }

    _flush() {
        if (this._queue.length === 0)
            return;
        const entries = this._queue;
        this._queue = [];
        this._timer.call('RecordUsage', new GLib.Variant('(a(ttss))', [entries]),
            Gio.DBusCallFlags.NONE, -1, null, (proxy, res) => {
                try {
                    proxy.call_finish(res);
                } catch (e) {
                    console.warn(`${this.uuid}: recording ${entries.length} app usage periods failed: ${e.message}`);
                    // keep them for the next flush (oldest dropped past MAX_QUEUE); not after disable()
                    if (this._tracker) {
                        this._queue = entries.concat(this._queue).slice(-MAX_QUEUE);
                    }
                }
            });
    }
}
